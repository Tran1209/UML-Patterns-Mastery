using System;
using System.Collections.Generic;
using Godot;
using Godot3DArena.Core.Hybrid;

namespace Godot3DArena.Gameplay.Hybrid;

public enum HybridLootSourceType
{
	Ground = 0,
	Chest = 1,
	Airdrop = 2,
	DeathBox = 3
}

/// <summary>
/// Ruong Khu Vuc, Vat Pham Roi, Hom Thinh Do (roi tu troi + cot sang) va Hom Xac 3D tren Map720.
/// Tich hop khoa chong rua do (Swap Laundering Protection): chi phan ra trang bi co VictimId cua ke dich.
/// </summary>
public partial class HybridLootContainer3D : Node3D
{
	public event Action<HybridLootContainer3D> LootChanged;
	public event Action<HybridLootContainer3D> ContainerDepleted;

	public HybridLootSourceType SourceType { get; private set; } = HybridLootSourceType.Chest;
	public bool AllowSalvageTeammate { get; set; }
	public string ContainerTitle { get; private set; } = "Rương Tiếp Tế";
	public int StoredGold { get; private set; }
	public List<HybridItemInstance> LootItems { get; } = new();
	public float InteractRadius { get; set; } = 2.8f;

	private Node3D _visualRoot;
	private Label3D _label3d;
	private float _dropAltitude;
	private float _popUpTimer;
	private float _timeAcc;
	private Color? _customGroundColor;

	public override void _Ready()
	{
		BuildVisuals();
		RefreshLabel();
	}

	public override void _Process(double delta)
	{
		float dt = (float)delta;
		_timeAcc += dt;
		if (_dropAltitude > 0f)
		{
			_dropAltitude = MathF.Max(0f, _dropAltitude - dt * 9.5f);
			if (_visualRoot != null && IsInstanceValid(_visualRoot))
				_visualRoot.Position = new Vector3(0f, _dropAltitude, 0f);
		}
		else if (_popUpTimer > 0f)
		{
			_popUpTimer = MathF.Max(0f, _popUpTimer - dt);
			float p = 1f - (_popUpTimer / 0.32f);
			float arcY = Mathf.Sin(p * Mathf.Pi) * 1.15f + 0.25f;
			float sc = Mathf.Lerp(0.45f, 1.0f, MathF.Min(1f, p * 2.2f));
			if (_visualRoot != null && IsInstanceValid(_visualRoot))
			{
				_visualRoot.Position = new Vector3(0f, arcY, 0f);
				_visualRoot.Scale = new Vector3(sc, sc, sc);
				_visualRoot.RotateY(dt * 5.2f);
			}
		}
		else if (SourceType == HybridLootSourceType.Ground && _visualRoot != null && IsInstanceValid(_visualRoot))
		{
			_visualRoot.Scale = Vector3.One;
			_visualRoot.Position = new Vector3(0f, 0.25f + Mathf.Sin(_timeAcc * 3.2f) * 0.12f, 0f);
			_visualRoot.RotateY(dt * 1.6f);
		}
	}

	public void SetupAsChest(int goldAmt, List<HybridItemInstance> items, string title = "Rương Khu Vực")
	{
		SourceType = HybridLootSourceType.Chest;
		ContainerTitle = title;
		StoredGold = goldAmt;
		LootItems.Clear();
		if (items != null) LootItems.AddRange(items);
		if (IsInsideTree()) RebuildVisuals();
	}

	public void SetupAsGround(List<HybridItemInstance> items, int goldAmt = 0, string title = "Vật Phẩm Rơi", Color? accentColor = null, bool popOut = false)
	{
		SourceType = HybridLootSourceType.Ground;
		ContainerTitle = title;
		StoredGold = goldAmt;
		_customGroundColor = accentColor;
		_popUpTimer = popOut ? 0.32f : 0f;
		LootItems.Clear();
		if (items != null) LootItems.AddRange(items);
		if (IsInsideTree()) RebuildVisuals();
	}

	public void SetupAsAirdrop(List<HybridItemInstance> items, int goldAmt = 380, bool dropFromSky = true)
	{
		SourceType = HybridLootSourceType.Airdrop;
		ContainerTitle = "HÒM THÍNH ĐỎ";
		StoredGold = goldAmt;
		LootItems.Clear();
		if (items != null) LootItems.AddRange(items);
		_dropAltitude = dropFromSky ? 18f : 0f;
		if (IsInsideTree()) RebuildVisuals();
	}

	public void SetupAsDeathBox(int victimGold, List<HybridItemInstance> droppedItems, int bounty = 200, int shutdownBonus = 0, string victimName = "Kẻ Địch")
	{
		SourceType = HybridLootSourceType.DeathBox;
		ContainerTitle = $"Hòm Xác: {victimName}";
		StoredGold = bounty + (int)(victimGold * 0.30f) + shutdownBonus;
		LootItems.Clear();
		if (droppedItems != null) LootItems.AddRange(droppedItems);
		if (IsInsideTree()) RebuildVisuals();
	}

	/// <summary>
	/// Khoa cung chong rua do (Swap Laundering): chi mon trong DeathBox co VictimId cua ke dich moi duoc Phan Ra.
	/// </summary>
	public bool CanSalvageItem(HybridItemInstance inst, HybridInventory looter)
	{
		if (inst == null || looter == null) return false;
		if (SourceType != HybridLootSourceType.DeathBox) return false;
		if (inst.VictimId == -1) return false;
		if (inst.VictimId == looter.PlayerId) return false;
		if (!AllowSalvageTeammate && looter.TeamId != -1 && inst.VictimTeamId == looter.TeamId) return false;
		return true;
	}

	public bool IsRecommendedUpgrade(HybridItemInstance inst, HybridInventory looter)
	{
		HybridItemDefinition def = inst?.GetData();
		if (def == null || looter == null) return false;
		if (def.Category == "CONSUMABLE") return false;
		if (!looter.IsRoleCompatible(def)) return false;
		return def.Tier > looter.GetEquippedTier(def.Category);
	}

	public bool HasAutoLootableContent(bool collectConsumables = true)
	{
		if (StoredGold > 0) return true;
		if (collectConsumables)
		{
			for (int i = 0; i < LootItems.Count; i++)
			{
				if (LootItems[i]?.GetData()?.Category == "CONSUMABLE")
					return true;
			}
		}
		return false;
	}

	public (int GoldGained, List<HybridItemInstance> ConsumablesGained) AutoLootFor(HybridInventory looter, bool collectConsumables = true)
	{
		int gainedGold = 0;
		var gainedCons = new List<HybridItemInstance>();
		if (looter == null) return (0, gainedCons);

		if (StoredGold > 0)
		{
			gainedGold = StoredGold;
			looter.AddGold(StoredGold);
			StoredGold = 0;
		}

		if (collectConsumables)
		{
			for (int i = LootItems.Count - 1; i >= 0; i--)
			{
				HybridItemInstance inst = LootItems[i];
				if (inst.GetData()?.Category == "CONSUMABLE")
				{
					gainedCons.Add(inst);
					LootItems.RemoveAt(i);
				}
			}
		}

		if (gainedGold > 0 || gainedCons.Count > 0 || (StoredGold <= 0 && LootItems.Count == 0))
			EmitAndCheckEmpty();
		return (gainedGold, gainedCons);
	}

	public bool SwapItem(string uid, HybridInventory looter)
	{
		int idx = LootItems.FindIndex(x => x.Uid == uid);
		if (idx < 0 || looter == null) return false;

		HybridItemInstance newItem = LootItems[idx];
		HybridItemInstance oldItem = looter.EquipAndReturnOld(newItem);
		if (oldItem != null)
			LootItems[idx] = oldItem;
		else
			LootItems.RemoveAt(idx);

		EmitAndCheckEmpty();
		return true;
	}

	public int TrySalvage(string uid, HybridInventory looter)
	{
		int idx = LootItems.FindIndex(x => x.Uid == uid);
		if (idx < 0 || looter == null) return 0;

		HybridItemInstance inst = LootItems[idx];
		if (!CanSalvageItem(inst, looter)) return 0;

		int gain = (inst.GetData()?.SalvageGold ?? 0) * inst.StackCount;
		LootItems.RemoveAt(idx);
		if (gain > 0) looter.AddGold(gain);
		EmitAndCheckEmpty();
		return gain;
	}

	public int SalvageAllInferior(HybridInventory looter)
	{
		if (SourceType != HybridLootSourceType.DeathBox || looter == null) return 0;
		int totalGold = 0;
		for (int i = LootItems.Count - 1; i >= 0; i--)
		{
			HybridItemInstance inst = LootItems[i];
			if (!CanSalvageItem(inst, looter)) continue;
			if (!IsRecommendedUpgrade(inst, looter))
			{
				totalGold += (inst.GetData()?.SalvageGold ?? 0) * inst.StackCount;
				LootItems.RemoveAt(i);
			}
		}
		if (totalGold > 0)
		{
			looter.AddGold(totalGold);
			EmitAndCheckEmpty();
		}
		return totalGold;
	}

	private void EmitAndCheckEmpty()
	{
		RefreshLabel();
		LootChanged?.Invoke(this);
		if (StoredGold <= 0 && LootItems.Count == 0)
		{
			ContainerDepleted?.Invoke(this);
			QueueFree();
		}
	}

	private void RebuildVisuals()
	{
		if (_visualRoot != null && IsInstanceValid(_visualRoot))
			_visualRoot.QueueFree();
		BuildVisuals();
		RefreshLabel();
	}

	private void BuildVisuals()
	{
		_visualRoot = new Node3D { Position = new Vector3(0f, _dropAltitude, 0f) };
		AddChild(_visualRoot);

		var body = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
		var mat = new StandardMaterial3D { EmissionEnabled = true };

		switch (SourceType)
		{
			case HybridLootSourceType.Ground:
				Color gCol = _customGroundColor ?? new Color(0.35f, 0.85f, 1.0f);
				body.Mesh = new PrismMesh { Size = new Vector3(0.75f, 0.75f, 0.75f) };
				mat.AlbedoColor = gCol;
				mat.Emission = gCol.Darkened(0.22f);
				mat.EmissionEnergyMultiplier = 1.45f;
				body.Position = new Vector3(0f, 0.45f, 0f);
				break;

			case HybridLootSourceType.Chest:
				body.Mesh = new BoxMesh { Size = new Vector3(1.18f, 0.80f, 0.84f) };
				mat.AlbedoColor = new Color(0.55f, 0.36f, 0.14f);
				mat.Emission = new Color(0.88f, 0.62f, 0.14f);
				mat.EmissionEnergyMultiplier = 0.65f;
				body.Position = new Vector3(0f, 0.40f, 0f);
				break;

			case HybridLootSourceType.Airdrop:
				body.Mesh = new BoxMesh { Size = new Vector3(1.55f, 1.32f, 1.55f) };
				mat.AlbedoColor = new Color(0.80f, 0.14f, 0.18f);
				mat.Emission = new Color(1.0f, 0.22f, 0.28f);
				mat.EmissionEnergyMultiplier = 1.4f;
				body.Position = new Vector3(0f, 0.66f, 0f);

				var beam = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
				beam.Mesh = new CylinderMesh { TopRadius = 0.26f, BottomRadius = 0.55f, Height = 18f };
				beam.MaterialOverride = new StandardMaterial3D
				{
					Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
					ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
					BlendMode = BaseMaterial3D.BlendModeEnum.Add,
					AlbedoColor = new Color(1.0f, 0.22f, 0.28f, 0.26f)
				};
				beam.Position = new Vector3(0f, 9.0f, 0f);
				_visualRoot.AddChild(beam);
				break;

			case HybridLootSourceType.DeathBox:
				body.Mesh = new BoxMesh { Size = new Vector3(1.15f, 0.92f, 0.92f) };
				mat.AlbedoColor = new Color(0.28f, 0.16f, 0.40f);
				mat.Emission = new Color(0.76f, 0.28f, 0.98f);
				mat.EmissionEnergyMultiplier = 1.2f;
				body.Position = new Vector3(0f, 0.46f, 0f);
				break;
		}

		body.MaterialOverride = mat;
		_visualRoot.AddChild(body);

		var ring = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
		ring.Mesh = new CylinderMesh { TopRadius = 2.2f, BottomRadius = 2.2f, Height = 0.03f };
		ring.MaterialOverride = new StandardMaterial3D
		{
			Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
			ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
			AlbedoColor = new Color(mat.Emission.R, mat.Emission.G, mat.Emission.B, 0.22f)
		};
		ring.Position = new Vector3(0f, 0.04f, 0f);
		AddChild(ring);

		_label3d = new Label3D
		{
			Billboard = BaseMaterial3D.BillboardModeEnum.Enabled,
			FontSize = 26,
			OutlineSize = 8,
			Position = new Vector3(0f, 1.75f, 0f)
		};
		_visualRoot.AddChild(_label3d);
	}

	private void RefreshLabel()
	{
		if (_label3d == null || !IsInstanceValid(_label3d)) return;
		string goldPart = StoredGold > 0 ? $" | +{StoredGold}G" : "";
		_label3d.Text = $"{ContainerTitle} ({LootItems.Count} món{goldPart})";
		_label3d.Modulate = SourceType switch
		{
			HybridLootSourceType.DeathBox => new Color(0.88f, 0.62f, 1.0f),
			HybridLootSourceType.Airdrop => new Color(1.0f, 0.42f, 0.45f),
			HybridLootSourceType.Chest => new Color(1.0f, 0.86f, 0.45f),
			_ => new Color(0.75f, 0.94f, 1.0f)
		};
	}
}
