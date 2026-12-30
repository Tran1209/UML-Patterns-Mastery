using Godot;
using Godot3DArena.Core.Hybrid;

namespace Godot3DArena.Gameplay.Hybrid;

/// <summary>
/// Giao dien muc tieu chien dau dung chung cho Local Player, AI Bot va Quai Rung tren Map 720.
/// </summary>
public interface IHybridCombatTarget
{
	int FighterId { get; }
	int TeamId { get; }
	string DisplayName { get; }
	bool IsAlive { get; }
	bool IsMonster { get; }
	bool IsStealthed { get; }
	bool IsInBush { get; }
	int BushPatchId { get; }
	bool HasActiveStealth { get; }
	float CurrentHp { get; }
	float MaxHp { get; }
	Vector3 WorldPosition { get; }
	HybridInventory Inventory { get; }

	void ReceiveDamage(
		float rawDamage,
		bool isMagic,
		IHybridCombatTarget attacker,
		float pctPen = 0f,
		bool applyAntiHeal = false,
		float slowPct = 0f,
		bool isSkill = false,
		bool attackerFromBush = false);

	void ReceiveTrueDamage(float rawDamage, string reason = "");
	void HealTarget(float amount);
	void ApplySlow(float factor, float duration);
}
