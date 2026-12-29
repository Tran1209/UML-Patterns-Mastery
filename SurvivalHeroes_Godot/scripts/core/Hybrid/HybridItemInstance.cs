using System;

namespace Godot3DArena.Core.Hybrid;

/// <summary>
/// The hien dong cua mot trang bi / vat pham tieu hao.
/// Giu dau an VictimId / VictimTeamId de khoa chong rua do (Swap Laundering) trong Hom Xac.
/// </summary>
public sealed class HybridItemInstance
{
	private static long _uidSeq;

	public string Uid { get; }
	public string ItemId { get; set; }
	public int StackCount { get; set; }

	// -1 = Do ca nhan / ruong / mua shop (BI KHOA PHAN RA). >= 0 = Do roi tu ke dich.
	public int VictimId { get; private set; } = -1;
	public int VictimTeamId { get; private set; } = -1;

	public HybridItemInstance(string itemId, int stackCount = 1)
	{
		ItemId = itemId;
		StackCount = Math.Max(1, stackCount);
		Uid = $"{itemId}_{System.Threading.Interlocked.Increment(ref _uidSeq)}";
	}

	public HybridItemDefinition GetData() => HybridItemDatabase.Instance.GetItem(ItemId);

	public void MarkAsDeathLoot(int ownerId, int ownerTeamId)
	{
		VictimId = ownerId;
		VictimTeamId = ownerTeamId;
	}

	public void ClearLootOrigin()
	{
		VictimId = -1;
		VictimTeamId = -1;
	}
}
