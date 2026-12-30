using System;
using System.Collections.Generic;
using Godot;
using Godot3DArena.Core.Hybrid;

namespace Godot3DArena.Gameplay.Hybrid;

public enum DestructiblePropKind
{
	WoodenCrate = 0,
	WoodenBarrel = 1,
	IronChest = 2,
	GoldenChest = 3,
	WoodenBarricade = 4
}

/// <summary>
/// Boc cac prop tuong tac co san tren Map720 (Ruong Sat, Ruong Hoang Kim, Thung Go, Thung Ruou, Rao Go)
/// thanh muc tieu co the danh vo -> bien mat -> roi trang bi / vang / tieu hao.
/// Khong xoa node goc cua Map720 ma an + tat collider de co the khoi phuc sach se khi RestartMatch().
/// </summary>
public sealed class HybridDestructibleProp : IHybridCombatTarget
{
	public int FighterId { get; }
	public int TeamId => -2;
	public string DisplayName { get; }
	public bool IsAlive => !IsBroken && PropNode != null && GodotObject.IsInstanceValid(PropNode);
	public bool IsMonster => false;
	public bool IsStealthed => false;
	public bool IsInBush => false;
	public int BushPatchId => 0;
	public bool HasActiveStealth => false;
	public float CurrentHp { get; private set; }
	public float MaxHp { get; }
	public Vector3 WorldPosition => PropNode != null && GodotObject.IsInstanceValid(PropNode) ? PropNode.GlobalPosition : _cachedPosition;
	public HybridInventory Inventory => null;

	public Node3D PropNode { get; }
	public DestructiblePropKind Kind { get; }
	public string LootTier { get; }
	public float HitRadius { get; }
	public bool IsBroken { get; private set; }

	private readonly HybridMatchDirector _director;
	private readonly Action<HybridDestructibleProp, IHybridCombatTarget> _onBroken;
	private readonly Vector3 _originalScale;
	private readonly Vector3 _cachedPosition;
	private readonly float _minDamagePerHit;
	private readonly List<CollisionShape3D> _colliders = new();
	private readonly List<(CollisionObject3D Body, uint Layer)> _collisionBodies = new();

	private Node3D _hpBarRoot;
	private MeshInstance3D _hpBarFill;
	private Tween _hitTween;

	public HybridDestructibleProp(
		int propId,
		Node3D propNode,
		DestructiblePropKind kind,
		string lootTier,
		HybridMatchDirector director,
		Action<HybridDestructibleProp, IHybridCombatTarget> onBroken)
	{
		FighterId = propId;
		PropNode = propNode;
		Kind = kind;
		LootTier = string.IsNullOrWhiteSpace(lootTier) ? "normal" : lootTier;
		_director = director;
		_onBroken = onBroken;
		_originalScale = propNode.Scale;
		_cachedPosition = propNode.GlobalPosition;

		switch (kind)
		{
			case DestructiblePropKind.GoldenChest:
				DisplayName = "Rương Hoàng Kim";
				MaxHp = 280f;
				_minDamagePerHit = 70f;
				HitRadius = 1.45f;
				break;
			case DestructiblePropKind.IronChest:
				DisplayName = LootTier == "high" ? "Rương Sắt Cao Cấp" : "Rương Sắt";
				MaxHp = 190f;
				_minDamagePerHit = 64f;
				HitRadius = 1.15f;
				break;
			case DestructiblePropKind.WoodenBarricade:
				DisplayName = "Rào Gỗ";
				MaxHp = 180f;
				_minDamagePerHit = 60f;
				HitRadius = 1.45f;
				break;
			case DestructiblePropKind.WoodenBarrel:
				DisplayName = "Thùng Rượu";
				MaxHp = 110f;
				_minDamagePerHit = 55f;
				HitRadius = 0.95f;
				break;
			default:
				DisplayName = "Thùng Gỗ";
				MaxHp = 110f;
				_minDamagePerHit = 55f;
				HitRadius = 1.02f;
				break;
		}

		CurrentHp = MaxHp;
		CollectPhysicsNodes(propNode);
	}

	public IEnumerable<ulong> GetCollisionBodyIds()
	{
		for (int i = 0; i < _collisionBodies.Count; i++)
		{
			if (GodotObject.IsInstanceValid(_collisionBodies[i].Body))
				yield return _collisionBodies[i].Body.GetInstanceId();
		}
	}

	public void ResetProp()
	{
		IsBroken = false;
		CurrentHp = MaxHp;
		RemoveHpBar();

		if (_hitTween != null && GodotObject.IsInstanceValid(_hitTween))
			_hitTween.Kill();
		_hitTween = null;

		if (PropNode != null && GodotObject.IsInstanceValid(PropNode))
		{
			PropNode.Visible = true;
			PropNode.Scale = _originalScale;
		}

		for (int i = 0; i < _collisionBodies.Count; i++)
		{
			var entry = _collisionBodies[i];
			if (GodotObject.IsInstanceValid(entry.Body))
				entry.Body.CollisionLayer = entry.Layer;
		}
		for (int i = 0; i < _colliders.Count; i++)
		{
			if (GodotObject.IsInstanceValid(_colliders[i]))
				_colliders[i].SetDeferred(CollisionShape3D.PropertyName.Disabled, false);
		}
	}

	public void ReceiveDamage(
		float rawDamage,
		bool isMagic,
		IHybridCombatTarget attacker,
		float pctPen = 0f,
		bool applyAntiHeal = false,
		float slowPct = 0f,
		bool isSkill = false,
		bool attackerFromBush = false)
	{
		if (!IsAlive || rawDamage <= 0f) return;

		float applied = MathF.Max(_minDamagePerHit, rawDamage);
		CurrentHp -= applied;

		if (attacker == _director)
			_director.RecordPlayerDamageDealt((int)applied, isSkill);

		Color hitCol = Kind == DestructiblePropKind.GoldenChest
			? new Color(1.0f, 0.86f, 0.28f)
			: new Color(1.0f, 0.78f, 0.42f);
		_director?.SpawnFloatingText(WorldPosition + new Vector3(0f, 1.55f, 0f), $"-{(int)applied}", hitCol);

		if (CurrentHp <= 0f)
		{
			Break(attacker);
		}
		else
		{
			PlayHitShake();
			UpdateHpBar();
		}
	}

	public void ReceiveTrueDamage(float rawDamage, string reason = "")
	{
		// Vong Bo khong pha huy ruong/thung go
		if (reason == "Vòng Bo") return;
		ReceiveDamage(rawDamage, false, null);
	}

	public void HealTarget(float amount) { }
	public void ApplySlow(float factor, float duration) { }

	private void Break(IHybridCombatTarget breaker)
	{
		if (IsBroken) return;
		IsBroken = true;
		CurrentHp = 0f;
		RemoveHpBar();

		if (_hitTween != null && GodotObject.IsInstanceValid(_hitTween))
			_hitTween.Kill();
		_hitTween = null;

		if (PropNode != null && GodotObject.IsInstanceValid(PropNode))
			PropNode.Visible = false;

		for (int i = 0; i < _collisionBodies.Count; i++)
		{
			var entry = _collisionBodies[i];
			if (GodotObject.IsInstanceValid(entry.Body))
				entry.Body.CollisionLayer = 0;
		}
		for (int i = 0; i < _colliders.Count; i++)
		{
			if (GodotObject.IsInstanceValid(_colliders[i]))
				_colliders[i].SetDeferred(CollisionShape3D.PropertyName.Disabled, true);
		}

		_onBroken?.Invoke(this, breaker);
	}

	private void PlayHitShake()
	{
		if (PropNode == null || !GodotObject.IsInstanceValid(PropNode)) return;
		if (_hitTween != null && GodotObject.IsInstanceValid(_hitTween))
			_hitTween.Kill();

		PropNode.Scale = new Vector3(_originalScale.X * 1.12f, _originalScale.Y * 0.84f, _originalScale.Z * 1.12f);
		_hitTween = PropNode.CreateTween();
		_hitTween.TweenProperty(PropNode, "scale", _originalScale, 0.14).SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.Out);
	}

	private void UpdateHpBar()
	{
		if (_director == null) return;
		if (_hpBarRoot == null || !GodotObject.IsInstanceValid(_hpBarRoot))
		{
			_hpBarRoot = _director.CreatePropHpBar(WorldPosition + new Vector3(0f, Kind == DestructiblePropKind.GoldenChest ? 2.15f : 1.55f, 0f), Kind, out _hpBarFill);
		}
		if (_hpBarFill != null && GodotObject.IsInstanceValid(_hpBarFill))
		{
			float ratio = Mathf.Clamp(CurrentHp / MathF.Max(1f, MaxHp), 0.04f, 1f);
			_hpBarFill.Scale = new Vector3(ratio, 1f, 1f);
		}
	}

	private void RemoveHpBar()
	{
		if (_hpBarRoot != null && GodotObject.IsInstanceValid(_hpBarRoot))
			_hpBarRoot.QueueFree();
		_hpBarRoot = null;
		_hpBarFill = null;
	}

	private void CollectPhysicsNodes(Node root)
	{
		if (root == null) return;
		if (root is CollisionObject3D body)
			_collisionBodies.Add((body, body.CollisionLayer));
		if (root is CollisionShape3D shape)
			_colliders.Add(shape);

		foreach (Node ch in root.GetChildren())
			CollectPhysicsNodes(ch);
	}
}
