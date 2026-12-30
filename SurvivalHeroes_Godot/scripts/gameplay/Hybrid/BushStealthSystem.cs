using System;
using System.Collections.Generic;
using Godot;

namespace Godot3DArena.Gameplay.Hybrid;

public enum CombatantVisibilityMode
{
	Hidden = 0,
	SemiTransparent = 1,
	VisibleSolid = 2
}

public readonly struct StealthVisualStatus
{
	public readonly bool IsInBush;
	public readonly bool IsConcealed;
	public readonly bool IsRevealedByEnemyInSameBush;
	public readonly bool IsRevealedByCombatHit;

	public StealthVisualStatus(
		bool isInBush,
		bool isConcealed,
		bool isRevealedByEnemyInSameBush,
		bool isRevealedByCombatHit)
	{
		IsInBush = isInBush;
		IsConcealed = isConcealed;
		IsRevealedByEnemyInSameBush = isRevealedByEnemyInSameBush;
		IsRevealedByCombatHit = isRevealedByCombatHit;
	}

	public bool IsRevealed => IsRevealedByEnemyInSameBush || IsRevealedByCombatHit;
}

/// <summary>
/// He thong bui co & tam nhin MOBA cho Map 720:
/// - Quet cac vung co xanh dam tren ground_layout_mask.png (loai bo mat duong, vach da, noi that nha)
///   ket hop 160 bui co 3D (stealth_bush_zone) thanh luoi patchId 512x512 (tra cuu O(1)).
/// - Ho tro co che: ban trong suot cho ban than/dong doi, an hoan toan ke dich khac doi (ke ca the ten/HP/minimap),
///   hien hinh khi danh trung muc tieu tu trong bui, va cung hien nguyen hinh khi ca hai buoc vao cung bui.
/// </summary>
public sealed class BushStealthSystem
{
	public const int GridSize = 512;
	public const float GrassMaskThreshold = 0.45f;
	public const float RoadExcludeThreshold = 0.35f;
	public const float CliffExcludeHeight = 0.14f;
	public const float SameBushRevealMaxDist = 24.0f;
	public const float HitRevealDurationSec = 3.0f;

	private const string LayoutMaskPath = "res://assets/maps/map720/ground_layout_mask.png";
	private const string RoadMaskPath = "res://assets/maps/map720/road_mask.png";
	private const string HeightMaskPath = "res://assets/maps/map720/heightmap.png";

	private float _worldHalfExtent = 360f;
	private float _worldSize = 720f;
	private readonly int[] _patchGrid = new int[GridSize * GridSize];
	private readonly Dictionary<(int TargetId, int ObserverTeamId), float> _hitRevealTimers = new();
	private readonly List<(int TargetId, int ObserverTeamId)> _timerKeysBuffer = new();
	private readonly List<(int TargetId, int ObserverTeamId)> _expiredKeys = new();

	private readonly struct BuildingExclusion
	{
		public readonly Vector2 CenterXz;
		public readonly float HalfW;
		public readonly float HalfD;
		public readonly float CosY;
		public readonly float SinY;
		public readonly bool IsRound;

		public BuildingExclusion(Vector2 centerXz, float halfW, float halfD, float rotY, bool isRound)
		{
			CenterXz = centerXz;
			HalfW = halfW;
			HalfD = halfD;
			CosY = MathF.Cos(rotY);
			SinY = MathF.Sin(rotY);
			IsRound = isRound;
		}

		public bool Contains(float wx, float wz)
		{
			float dx = wx - CenterXz.X;
			float dz = wz - CenterXz.Y;
			float maxR = HalfW + HalfD;
			if (MathF.Abs(dx) > maxR || MathF.Abs(dz) > maxR)
				return false;

			float lx = dx * CosY - dz * SinY;
			float lz = dx * SinY + dz * CosY;
			if (IsRound)
			{
				float r = MathF.Max(HalfW, HalfD);
				return lx * lx + lz * lz <= r * r;
			}
			return MathF.Abs(lx) <= HalfW && MathF.Abs(lz) <= HalfD;
		}
	}

	public void BuildFromScene(SceneTree tree, float worldHalfExtent)
	{
		_worldHalfExtent = MathF.Max(40f, worldHalfExtent);
		_worldSize = _worldHalfExtent * 2f;
		Array.Clear(_patchGrid, 0, _patchGrid.Length);
		_hitRevealTimers.Clear();

		bool[] isBush = new bool[GridSize * GridSize];

		Image layoutImg = LoadMaskImage(LayoutMaskPath);
		Image roadImg = LoadMaskImage(RoadMaskPath);
		Image heightImg = LoadMaskImage(HeightMaskPath);

		if (layoutImg != null)
		{
			int lw = layoutImg.GetWidth();
			int lh = layoutImg.GetHeight();
			int rw = roadImg?.GetWidth() ?? 0;
			int rh = roadImg?.GetHeight() ?? 0;
			int hw = heightImg?.GetWidth() ?? 0;
			int hh = heightImg?.GetHeight() ?? 0;

			for (int gz = 0; gz < GridSize; gz++)
			{
				float v = (gz + 0.5f) / GridSize;
				int ly = Mathf.Clamp((int)(v * lh), 0, lh - 1);
				int ry = rh > 0 ? Mathf.Clamp((int)(v * rh), 0, rh - 1) : 0;
				int hy = hh > 0 ? Mathf.Clamp((int)(v * hh), 0, hh - 1) : 0;

				for (int gx = 0; gx < GridSize; gx++)
				{
					float u = (gx + 0.5f) / GridSize;
					int lx = Mathf.Clamp((int)(u * lw), 0, lw - 1);
					float grassR = layoutImg.GetPixel(lx, ly).R;
					if (grassR < GrassMaskThreshold)
						continue;

					if (roadImg != null)
					{
						int rx = Mathf.Clamp((int)(u * rw), 0, rw - 1);
						if (roadImg.GetPixel(rx, ry).R >= RoadExcludeThreshold)
							continue;
					}

					if (heightImg != null)
					{
						int hx = Mathf.Clamp((int)(u * hw), 0, hw - 1);
						if (heightImg.GetPixel(hx, hy).R >= CliffExcludeHeight)
							continue;
					}

					isBush[gz * GridSize + gx] = true;
				}
			}
		}

		// Loai bo phan san ben trong cac ngoi nha de dung trong nha khong bi tinh la bui co
		List<BuildingExclusion> buildings = CollectBuildingExclusions(tree);
		if (buildings.Count > 0)
		{
			for (int i = 0; i < buildings.Count; i++)
			{
				BuildingExclusion b = buildings[i];
				float bound = b.HalfW + b.HalfD + 1.5f;
				int minX = WorldToGridIndex(b.CenterXz.X - bound);
				int maxX = WorldToGridIndex(b.CenterXz.X + bound);
				int minZ = WorldToGridIndex(b.CenterXz.Y - bound);
				int maxZ = WorldToGridIndex(b.CenterXz.Y + bound);

				for (int gz = minZ; gz <= maxZ; gz++)
				{
					float wz = GridIndexToWorld(gz);
					int row = gz * GridSize;
					for (int gx = minX; gx <= maxX; gx++)
					{
						if (!isBush[row + gx]) continue;
						float wx = GridIndexToWorld(gx);
						if (b.Contains(wx, wz))
							isBush[row + gx] = false;
					}
				}
			}
		}

		// Hop nhat 160 bui co 3D (stealth_bush_zone) vao chung mask de nhan cung PatchId neu cham nhau
		int zoneCount = 0;
		if (tree != null)
		{
			foreach (Node n in tree.GetNodesInGroup("stealth_bush_zone"))
			{
				if (n is not Node3D n3 || !GodotObject.IsInstanceValid(n3)) continue;
				zoneCount++;
				float cx = n3.GlobalPosition.X;
				float cz = n3.GlobalPosition.Z;
				float rad = n3.HasMeta("bush_radius") ? MathF.Max(1.2f, (float)n3.GetMeta("bush_radius").AsDouble()) : 2.2f;
				float radSq = rad * rad;

				int minX = WorldToGridIndex(cx - rad);
				int maxX = WorldToGridIndex(cx + rad);
				int minZ = WorldToGridIndex(cz - rad);
				int maxZ = WorldToGridIndex(cz + rad);

				for (int gz = minZ; gz <= maxZ; gz++)
				{
					float wz = GridIndexToWorld(gz);
					float dz = wz - cz;
					int row = gz * GridSize;
					for (int gx = minX; gx <= maxX; gx++)
					{
						float wx = GridIndexToWorld(gx);
						float dx = wx - cx;
						if (dx * dx + dz * dz <= radSq)
							isBush[row + gx] = true;
					}
				}
			}
		}

		// Gan PatchId lien thong (4-connected BFS) de xac dinh chinh xac 2 nhan vat o "cung mot bui co"
		int[] queue = new int[GridSize * GridSize];
		int nextPatchId = 1;
		int bushCellCount = 0;

		for (int i = 0; i < isBush.Length; i++)
		{
			if (!isBush[i] || _patchGrid[i] != 0) continue;

			int patchId = nextPatchId++;
			int head = 0;
			int tail = 0;
			_patchGrid[i] = patchId;
			queue[tail++] = i;

			while (head < tail)
			{
				int curr = queue[head++];
				bushCellCount++;
				int cx = curr % GridSize;
				int cz = curr / GridSize;

				if (cx > 0)
				{
					int ni = curr - 1;
					if (isBush[ni] && _patchGrid[ni] == 0)
					{
						_patchGrid[ni] = patchId;
						queue[tail++] = ni;
					}
				}
				if (cx + 1 < GridSize)
				{
					int ni = curr + 1;
					if (isBush[ni] && _patchGrid[ni] == 0)
					{
						_patchGrid[ni] = patchId;
						queue[tail++] = ni;
					}
				}
				if (cz > 0)
				{
					int ni = curr - GridSize;
					if (isBush[ni] && _patchGrid[ni] == 0)
					{
						_patchGrid[ni] = patchId;
						queue[tail++] = ni;
					}
				}
				if (cz + 1 < GridSize)
				{
					int ni = curr + GridSize;
					if (isBush[ni] && _patchGrid[ni] == 0)
					{
						_patchGrid[ni] = patchId;
						queue[tail++] = ni;
					}
				}
			}
		}

		GD.Print($"[BushStealthSystem] Ready: {bushCellCount} bush cells across {nextPatchId - 1} patches ({zoneCount} 3D bushes, {buildings.Count} building exclusions).");
	}

	public void ResetMatchState()
	{
		_hitRevealTimers.Clear();
	}

	public void Tick(float dt)
	{
		if (_hitRevealTimers.Count == 0) return;

		_timerKeysBuffer.Clear();
		_expiredKeys.Clear();
		foreach (var kv in _hitRevealTimers)
			_timerKeysBuffer.Add(kv.Key);

		for (int i = 0; i < _timerKeysBuffer.Count; i++)
		{
			var key = _timerKeysBuffer[i];
			float rem = _hitRevealTimers[key] - dt;
			if (rem <= 0f)
				_expiredKeys.Add(key);
			else
				_hitRevealTimers[key] = rem;
		}

		for (int i = 0; i < _expiredKeys.Count; i++)
			_hitRevealTimers.Remove(_expiredKeys[i]);
	}

	public int GetBushPatchId(Vector3 worldPos)
	{
		int gx = WorldToGridIndex(worldPos.X);
		int gz = WorldToGridIndex(worldPos.Z);
		return _patchGrid[gz * GridSize + gx];
	}

	public bool IsInBush(Vector3 worldPos) => GetBushPatchId(worldPos) > 0;

	public void NotifyCombatHit(IHybridCombatTarget attacker, IHybridCombatTarget victim, bool firedFromBush = false)
	{
		if (attacker == null || victim == null || attacker == victim) return;
		if (attacker.TeamId != -1 && attacker.TeamId == victim.TeamId) return;

		if (attacker.IsInBush || firedFromBush || attacker.HasActiveStealth)
		{
			RevealTargetToTeam(attacker.FighterId, victim.TeamId, HitRevealDurationSec);
		}
	}

	public void RevealTargetToTeam(int targetFighterId, int observerTeamId, float durationSec = HitRevealDurationSec)
	{
		if (durationSec <= 0f) return;
		var key = (targetFighterId, observerTeamId);
		if (_hitRevealTimers.TryGetValue(key, out float existing))
			_hitRevealTimers[key] = MathF.Max(existing, durationSec);
		else
			_hitRevealTimers[key] = durationSec;
	}

	public bool IsRevealedToTeamByHit(int targetFighterId, int observerTeamId)
	{
		return _hitRevealTimers.TryGetValue((targetFighterId, observerTeamId), out float rem) && rem > 0f;
	}

	public bool AreInSameBush(IHybridCombatTarget a, IHybridCombatTarget b)
	{
		if (a == null || b == null || !a.IsAlive || !b.IsAlive) return false;
		if (a.IsMonster || b.IsMonster) return false;
		int pa = a.BushPatchId;
		if (pa <= 0 || pa != b.BushPatchId) return false;

		float dx = a.WorldPosition.X - b.WorldPosition.X;
		float dz = a.WorldPosition.Z - b.WorldPosition.Z;
		return dx * dx + dz * dz <= SameBushRevealMaxDist * SameBushRevealMaxDist;
	}

	public bool CanTeamSeeTarget(int observerTeamId, IHybridCombatTarget target, IReadOnlyList<IHybridCombatTarget> allTargets)
	{
		if (target == null || !target.IsAlive) return false;
		if (target.IsMonster) return true;
		if (observerTeamId != -1 && target.TeamId == observerTeamId) return true;

		if (target.HasActiveStealth)
			return IsRevealedToTeamByHit(target.FighterId, observerTeamId);

		if (!target.IsInBush)
			return true;

		if (IsRevealedToTeamByHit(target.FighterId, observerTeamId))
			return true;

		if (allTargets != null)
		{
			for (int i = 0; i < allTargets.Count; i++)
			{
				IHybridCombatTarget obs = allTargets[i];
				if (obs == null || !obs.IsAlive || obs.IsMonster) continue;
				if (obs.TeamId != observerTeamId) continue;
				if (AreInSameBush(obs, target))
					return true;
			}
		}

		return false;
	}

	public bool CanObserverSeeTarget(IHybridCombatTarget observer, IHybridCombatTarget target, IReadOnlyList<IHybridCombatTarget> allTargets)
	{
		if (observer == null || target == null || !target.IsAlive) return false;
		if (observer == target) return true;

		if (observer.IsMonster)
		{
			if (target.HasActiveStealth || target.IsInBush)
				return IsRevealedToTeamByHit(target.FighterId, observer.TeamId);
			return true;
		}

		return CanTeamSeeTarget(observer.TeamId, target, allTargets);
	}

	public StealthVisualStatus EvaluateOwnStealthStatus(IHybridCombatTarget unit, IReadOnlyList<IHybridCombatTarget> allTargets)
	{
		if (unit == null || !unit.IsAlive || unit.IsMonster)
			return new StealthVisualStatus(false, false, false, false);

		bool inBush = unit.IsInBush;
		bool activeStealth = unit.HasActiveStealth;
		if (!inBush && !activeStealth)
			return new StealthVisualStatus(false, false, false, false);

		bool revealedBySameBush = false;
		bool revealedByHit = false;

		if (allTargets != null)
		{
			for (int i = 0; i < allTargets.Count; i++)
			{
				IHybridCombatTarget other = allTargets[i];
				if (other == null || other == unit || !other.IsAlive) continue;
				if (other.TeamId == unit.TeamId) continue;

				if (!other.IsMonster && inBush && AreInSameBush(unit, other))
					revealedBySameBush = true;

				if (IsRevealedToTeamByHit(unit.FighterId, other.TeamId))
					revealedByHit = true;

				if (revealedBySameBush && revealedByHit)
					break;
			}
		}

		bool concealed = !(revealedBySameBush || revealedByHit);
		return new StealthVisualStatus(inBush, concealed, revealedBySameBush, revealedByHit);
	}

	public CombatantVisibilityMode GetVisibilityForLocalPlayer(
		IHybridCombatTarget target,
		int playerTeamId,
		IReadOnlyList<IHybridCombatTarget> allTargets)
	{
		if (target == null || !target.IsAlive)
			return CombatantVisibilityMode.Hidden;

		if (target.IsMonster)
			return CombatantVisibilityMode.VisibleSolid;

		if (target.TeamId == playerTeamId)
		{
			StealthVisualStatus status = EvaluateOwnStealthStatus(target, allTargets);
			return status.IsConcealed
				? CombatantVisibilityMode.SemiTransparent
				: CombatantVisibilityMode.VisibleSolid;
		}

		return CanTeamSeeTarget(playerTeamId, target, allTargets)
			? CombatantVisibilityMode.VisibleSolid
			: CombatantVisibilityMode.Hidden;
	}

	private int WorldToGridIndex(float worldCoord)
	{
		float norm = (worldCoord + _worldHalfExtent) / _worldSize;
		return Mathf.Clamp((int)(norm * GridSize), 0, GridSize - 1);
	}

	private float GridIndexToWorld(int idx)
	{
		float norm = (idx + 0.5f) / GridSize;
		return (norm - 0.5f) * _worldSize;
	}

	private static Image LoadMaskImage(string resPath)
	{
		string globalPath = ProjectSettings.GlobalizePath(resPath);
		if (FileAccess.FileExists(resPath))
		{
			var raw = new Image();
			if (raw.Load(globalPath) == Error.Ok && !raw.IsEmpty())
				return raw;
		}

		if (ResourceLoader.Exists(resPath))
		{
			Texture2D tex = ResourceLoader.Load<Texture2D>(resPath);
			Image img = tex?.GetImage();
			if (img != null && !img.IsEmpty())
			{
				if (img.IsCompressed())
					img.Decompress();
				return img;
			}
		}

		return null;
	}

	private static List<BuildingExclusion> CollectBuildingExclusions(SceneTree tree)
	{
		var list = new List<BuildingExclusion>();
		Node root = tree?.CurrentScene;
		if (root == null) return list;

		Node mapRoot = root.GetNodeOrNull("Map720") ?? root;
		Node poisNode = mapRoot.GetNodeOrNull("POIs");
		if (poisNode == null) return list;

		foreach (Node regionNode in poisNode.GetChildren())
		{
			foreach (Node bNode in regionNode.GetChildren())
			{
				if (bNode is not Node3D bn || !GodotObject.IsInstanceValid(bn)) continue;

				float bw = bn.HasMeta("width_m") ? (float)bn.GetMeta("width_m").AsDouble() : 6.0f;
				float bd = bn.HasMeta("depth_m") ? (float)bn.GetMeta("depth_m").AsDouble() : 6.0f;
				string shapeCat = bn.HasMeta("shape_category") ? bn.GetMeta("shape_category").AsString() : "";
				bool isRound = shapeCat is "round_hut_cluster" or "circular_temple";

				Node3D prefabSlot = bn.GetNodeOrNull<Node3D>("PrefabSlot");
				if (prefabSlot != null && prefabSlot.GetChildCount() > 0 && prefabSlot.GetChild(0) is Node3D firstPrefab)
				{
					if (firstPrefab.HasMeta("source_footprint_xz"))
					{
						Vector2 fp = firstPrefab.GetMeta("source_footprint_xz").AsVector2();
						bw = fp.X * MathF.Abs(firstPrefab.Scale.X);
						bd = fp.Y * MathF.Abs(firstPrefab.Scale.Z);
					}
				}

				float hw = MathF.Max(1.0f, bw * 0.5f + 0.35f);
				float hd = MathF.Max(1.0f, bd * 0.5f + 0.35f);
				list.Add(new BuildingExclusion(new Vector2(bn.GlobalPosition.X, bn.GlobalPosition.Z), hw, hd, bn.Rotation.Y, isRound));
			}
		}

		return list;
	}
}
