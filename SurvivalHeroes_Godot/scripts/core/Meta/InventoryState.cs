using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Godot3DArena.Core;

public enum InventoryCategory
{
	All,
	Potion,
	Tactical,
	AetherGem,
	Chest
}

public sealed record InventoryItemDefinition(
	string Id,
	string Name,
	string BadgeCode,
	InventoryCategory Category,
	ItemRarity Rarity,
	string Description,
	string StatsNote,
	int SellPriceGold,
	int PreferredBeltSlot = -1,
	int MaxPerMatch = 0,
	bool IsOpenable = false,
	string LinkedGemId = null,
	string IconPath = null);

internal sealed class InventorySavePayloadDto
{
	[JsonPropertyName("items")]
	public Dictionary<string, int> Items { get; set; } = new();

	[JsonPropertyName("belt_slots")]
	public List<string> BeltSlots { get; set; } = new();
}

/// <summary>
/// Singleton quan ly Kho Vat Pham & Dai Tiep Te 3 o ([F], [G], [C]) dung chung giua
/// Cua Hang, Tui Do, Mach Aether va MainArena. Luu JSON nhe (chi ID & so luong) len Talo Cloud Saves.
/// </summary>
public sealed class InventoryState
{
	public const int BeltSlotCount = 3;
	public static readonly string[] BeltHotkeys = { "[F]", "[G]", "[C]" };

	public static InventoryState Instance { get; } = new();

	public event Action InventoryChanged;

	public IReadOnlyList<InventoryItemDefinition> ItemCatalog { get; }

	private readonly Dictionary<string, InventoryItemDefinition> _itemsById;
	private readonly Dictionary<string, int> _itemCounts;
	private readonly string[] _beltSlots = new string[BeltSlotCount];

	private static readonly JsonSerializerOptions JsonOptions = new()
	{
		WriteIndented = false,
		PropertyNameCaseInsensitive = true
	};

	private InventoryState()
	{
		ItemCatalog = new List<InventoryItemDefinition>
		{
			// Thuoc (Hoi phuc)
			new("big_hp_potion", "Bình Máu Lớn", "HP", InventoryCategory.Potion, ItemRarity.Uncommon,
				"Hồi 60 HP trong 5 giây (phục hồi nhanh trong giao tranh)",
				"Hồi chiêu: 15s  |  Tối đa: 3/trận", 250, PreferredBeltSlot: 0, MaxPerMatch: 3,
				IconPath: "res://assets/ui/icons/items/big_hp_potion.png"),
			new("mana_potion", "Bình Mana", "MP", InventoryCategory.Potion, ItemRarity.Rare,
				"Hồi 50 MP tức thì để tung combo kỹ năng liên tiếp",
				"Hồi chiêu: 18s  |  Tối đa: 3/trận", 220, PreferredBeltSlot: 0, MaxPerMatch: 3,
				IconPath: "res://assets/ui/icons/items/mana_potion.png"),

			// Chien thuat & Ho tro
			new("speed_charm", "Bùa Tăng Tốc", "SPD", InventoryCategory.Tactical, ItemRarity.Rare,
				"+15% Tốc độ chạy trong 15 giây",
				"Hồi chiêu: 25s  |  Tối đa: 2/trận", 400, PreferredBeltSlot: 1, MaxPerMatch: 2,
				IconPath: "res://assets/ui/icons/items/speed_charm.png"),
			new("tactical_scroll", "Cuộn Chiến Thuật", "CUỘN", InventoryCategory.Tactical, ItemRarity.Epic,
				"Dịch chuyển ngắn vượt địa hình hoặc né chiêu cuối",
				"Hồi chiêu: 35s  |  Tối đa: 2/trận", 450, PreferredBeltSlot: 2, MaxPerMatch: 2,
				IconPath: "res://assets/ui/icons/items/tactical_scroll.png"),
			new("rune_cloak", "Áo Choàng Cổ Ngữ", "ÁO", InventoryCategory.Tactical, ItemRarity.Epic,
				"Ngoại trang pháp sư cổ ngữ (không cộng chỉ số trận đấu)",
				"Ngoại trang sưu tầm  |  Đấu trường công bằng", 1800,
				IconPath: "res://assets/ui/icons/items/rune_cloak.png"),
			new("gold_hammer", "Búa Rèn Vàng", "BÚA", InventoryCategory.Tactical, ItemRarity.Legendary,
				"Nguyên liệu quý dùng cho chế tạo & nâng cấp sự kiện",
				"Vật phẩm nguyên liệu hiếm", 900,
				IconPath: "res://assets/ui/icons/items/gold_hammer.png"),

			// Ruong & Goi qua (Tab Ruong)
			new("supply_chest", "Rương Tiếp Tế", "RƯƠNG", InventoryCategory.Chest, ItemRarity.Legendary,
				"Mở nhận ngẫu nhiên 1 Ngọc Mạch Aether bậc IV–V + Vàng thưởng",
				"Bấm MỞ NGAY để nhận quà vào kho", 600, IsOpenable: true,
				IconPath: "res://assets/ui/icons/items/supply_chest.png"),
			new("gold_pouch", "Túi Vàng Cổ", "VÀNG", InventoryCategory.Chest, ItemRarity.Legendary,
				"Mở nhận ngay 1,500 Vàng đồng bộ lên Talo Cloud",
				"Túi tài nguyên mở tức thì", 500, IsOpenable: true,
				IconPath: "res://assets/ui/icons/items/gold_pouch.png"),
			new("crystal_pack", "Gói Tinh Thạch", "TINH", InventoryCategory.Chest, ItemRarity.Rare,
				"Mở nhận 1 Ngọc Mạch Aether ngẫu nhiên (Sét / Thời Gian / Hỏa)",
				"Bấm MỞ NGAY để giải nén tinh thạch", 350, IsOpenable: true,
				IconPath: "res://assets/ui/icons/items/crystal_pack.png")
		};

		_itemsById = ItemCatalog.ToDictionary(i => i.Id, StringComparer.OrdinalIgnoreCase);

		// Kho mac dinh dong bo voi anh xem truoc v2
		_itemCounts = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase)
		{
			["big_hp_potion"] = 8,
			["mana_potion"] = 6,
			["speed_charm"] = 4,
			["tactical_scroll"] = 4,
			["supply_chest"] = 2,
			["gold_pouch"] = 3,
			["crystal_pack"] = 15
		};

		_beltSlots[0] = "big_hp_potion";
		_beltSlots[1] = "speed_charm";
		_beltSlots[2] = "tactical_scroll";
	}

	public InventoryItemDefinition FindItem(string itemId)
	{
		if (string.IsNullOrWhiteSpace(itemId)) return null;
		return _itemsById.TryGetValue(itemId, out InventoryItemDefinition def) ? def : null;
	}

	public int GetItemCount(string itemId)
	{
		if (string.IsNullOrWhiteSpace(itemId)) return 0;
		return _itemCounts.TryGetValue(itemId, out int count) ? Math.Max(0, count) : 0;
	}

	public string GetBeltSlotItemId(int slotIndex)
	{
		if (slotIndex < 0 || slotIndex >= BeltSlotCount) return string.Empty;
		return _beltSlots[slotIndex] ?? string.Empty;
	}

	public int FindEquippedBeltSlot(string itemId)
	{
		if (string.IsNullOrWhiteSpace(itemId)) return -1;
		for (int i = 0; i < BeltSlotCount; i++)
		{
			if (string.Equals(_beltSlots[i], itemId, StringComparison.OrdinalIgnoreCase))
			{
				return i;
			}
		}
		return -1;
	}

	public void AddItem(string itemId, int quantity = 1)
	{
		if (string.IsNullOrWhiteSpace(itemId) || quantity <= 0 || !_itemsById.ContainsKey(itemId)) return;
		_itemCounts[itemId] = GetItemCount(itemId) + quantity;
		InventoryChanged?.Invoke();
	}

	public bool TryConsumeItem(string itemId, int quantity = 1)
	{
		if (quantity <= 0 || string.IsNullOrWhiteSpace(itemId)) return false;
		int cur = GetItemCount(itemId);
		if (cur < quantity) return false;

		int next = cur - quantity;
		_itemCounts[itemId] = next;

		// Neu het sach vat pham trong kho -> tu thao khoi dai tiep te
		if (next == 0)
		{
			for (int i = 0; i < BeltSlotCount; i++)
			{
				if (string.Equals(_beltSlots[i], itemId, StringComparison.OrdinalIgnoreCase))
				{
					_beltSlots[i] = string.Empty;
				}
			}
		}

		InventoryChanged?.Invoke();
		return true;
	}

	public bool TryEquipToBelt(string itemId, int targetSlot, out string message)
	{
		InventoryItemDefinition def = FindItem(itemId);
		if (def == null || def.PreferredBeltSlot < 0)
		{
			message = "Vật phẩm này không thể gắn vào Đai Tiếp Tế.";
			return false;
		}

		if (GetItemCount(def.Id) <= 0)
		{
			message = $"Đã hết {def.Name} trong kho.";
			return false;
		}

		int slot = (targetSlot >= 0 && targetSlot < BeltSlotCount) ? targetSlot : def.PreferredBeltSlot;

		// Xoa o cu neu vat pham dang gan o khac tren dai
		int existingSlot = FindEquippedBeltSlot(def.Id);
		if (existingSlot >= 0 && existingSlot != slot)
		{
			_beltSlots[existingSlot] = string.Empty;
		}

		_beltSlots[slot] = def.Id;
		InventoryChanged?.Invoke();
		message = $"Đã gắn {def.Name} vào ô {BeltHotkeys[slot]} của Đai Tiếp Tế!";
		return true;
	}

	public bool TryUnequipBeltSlot(int slotIndex, out string message)
	{
		message = string.Empty;
		if (slotIndex < 0 || slotIndex >= BeltSlotCount) return false;
		if (string.IsNullOrEmpty(_beltSlots[slotIndex])) return false;

		InventoryItemDefinition def = FindItem(_beltSlots[slotIndex]);
		_beltSlots[slotIndex] = string.Empty;
		InventoryChanged?.Invoke();
		message = $"Đã tháo {def?.Name ?? "vật phẩm"} khỏi ô {BeltHotkeys[slotIndex]}.";
		return true;
	}

	public string SerializeToJson()
	{
		var dto = new InventorySavePayloadDto
		{
			Items = new Dictionary<string, int>(_itemCounts, StringComparer.OrdinalIgnoreCase),
			BeltSlots = _beltSlots.Select(s => s ?? string.Empty).ToList()
		};
		return JsonSerializer.Serialize(dto, JsonOptions);
	}

	public bool TryLoadFromJson(string json)
	{
		if (string.IsNullOrWhiteSpace(json)) return false;

		try
		{
			InventorySavePayloadDto dto = JsonSerializer.Deserialize<InventorySavePayloadDto>(json, JsonOptions);
			if (dto == null) return false;

			if (dto.Items != null)
			{
				_itemCounts.Clear();
				foreach (KeyValuePair<string, int> kv in dto.Items)
				{
					if (_itemsById.ContainsKey(kv.Key))
					{
						_itemCounts[kv.Key] = Math.Max(0, kv.Value);
					}
				}
			}

			if (dto.BeltSlots != null)
			{
				for (int i = 0; i < BeltSlotCount; i++)
				{
					string raw = i < dto.BeltSlots.Count ? dto.BeltSlots[i] : string.Empty;
					_beltSlots[i] = (!string.IsNullOrWhiteSpace(raw) && _itemsById.ContainsKey(raw) && GetItemCount(raw) > 0)
						? raw
						: string.Empty;
				}
			}

			InventoryChanged?.Invoke();
			return true;
		}
		catch
		{
			return false;
		}
	}
}
