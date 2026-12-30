using System;
using System.Collections.Generic;
using System.Text.Json;
using System.Text.Json.Serialization;
using Godot;

namespace Godot3DArena.Core.Hybrid;

public sealed class HybridStatMod
{
	[JsonPropertyName("stat")]
	public string Stat { get; set; } = string.Empty;

	[JsonPropertyName("type")]
	public string Type { get; set; } = "FLAT";

	[JsonPropertyName("value")]
	public float Value { get; set; }
}

public sealed class HybridItemDefinition
{
	public string Id { get; set; } = string.Empty;

	[JsonPropertyName("name")]
	public string Name { get; set; } = string.Empty;

	[JsonPropertyName("category")]
	public string Category { get; set; } = "WEAPON";

	[JsonPropertyName("tier")]
	public int Tier { get; set; } = 1;

	[JsonPropertyName("branch_group")]
	public string BranchGroup { get; set; } = string.Empty;

	[JsonPropertyName("recommended_roles")]
	public List<string> RecommendedRoles { get; set; } = new();

	[JsonPropertyName("buy_price")]
	public int BuyPrice { get; set; }

	[JsonPropertyName("upgrade_cost")]
	public int UpgradeCost { get; set; }

	[JsonPropertyName("salvage_gold")]
	public int SalvageGold { get; set; }

	[JsonPropertyName("switch_cost")]
	public int SwitchCost { get; set; }

	[JsonPropertyName("max_stack")]
	public int MaxStack { get; set; } = 1;

	[JsonPropertyName("active_cooldown")]
	public float ActiveCooldown { get; set; } = 10f;

	[JsonPropertyName("next_tier_ids")]
	public List<string> NextTierIds { get; set; } = new();

	[JsonPropertyName("stats")]
	public List<HybridStatMod> Stats { get; set; } = new();

	[JsonPropertyName("passive_id")]
	public string PassiveId { get; set; } = string.Empty;
}

public sealed record ShortTagInfo(string Tag, Color Color);

/// <summary>
/// Kho du lieu tinh cho he thong Phoi Thich Ung (Adaptive Core) va cay nang cap T1..T6
/// dong bo 100% tu hybrid_items.json.
/// </summary>
public sealed class HybridItemDatabase
{
	public const string ItemsJsonPath = "res://assets/data/hybrid_items.json";

	public static HybridItemDatabase Instance { get; } = new();

	public static readonly string[] SlotOrder = { "WEAPON", "ARMOR", "BOOTS", "ACCESSORY" };

	public static readonly IReadOnlyDictionary<string, string> BaseItemByCategory = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
	{
		["WEAPON"] = "wpn_core_t1",
		["ARMOR"] = "arm_core_t1",
		["BOOTS"] = "bot_core_t1",
		["ACCESSORY"] = "acc_core_t1"
	};

	public static readonly IReadOnlyDictionary<string, string> SlotLabels = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
	{
		["WEAPON"] = "VŨ KHÍ",
		["ARMOR"] = "GIÁP",
		["BOOTS"] = "GIÀY",
		["ACCESSORY"] = "PHỤ KIỆN"
	};

	private static readonly Dictionary<int, string> TierNames = new()
	{
		[1] = "Trắng (T1)",
		[2] = "Lục (T2)",
		[3] = "Lam (T3)",
		[4] = "Tím (T4)",
		[5] = "Cam (T5)",
		[6] = "Đỏ Thính (T6)"
	};

	private static readonly Dictionary<int, Color> TierColors = new()
	{
		[0] = new Color(0.32f, 0.35f, 0.42f),
		[1] = new Color(0.85f, 0.87f, 0.91f),
		[2] = new Color(0.22f, 0.85f, 0.45f),
		[3] = new Color(0.24f, 0.62f, 0.98f),
		[4] = new Color(0.74f, 0.35f, 0.98f),
		[5] = new Color(0.98f, 0.58f, 0.15f),
		[6] = new Color(0.96f, 0.22f, 0.28f)
	};

	private static readonly Dictionary<string, string> PassiveDescriptions = new(StringComparer.OrdinalIgnoreCase)
	{
		["passive_anti_heal_40"] = "Đòn đánh/chiêu giảm 40% hồi máu mục tiêu trong 3s",
		["passive_armor_pen_35"] = "Xuyên 35% Giáp & Kháng phép mục tiêu",
		["passive_spell_burst"] = "Tung chiêu gây thêm 90 (+35% Phép) sát thương nổ",
		["passive_execute_slash"] = "Mục tiêu dưới 35% máu chịu thêm 25% sát thương",
		["passive_thorn_reflect"] = "Phản lại 22% sát thương nhận vào lên kẻ tấn công",
		["passive_frost_shield"] = "Khi bị đánh làm chậm 25% tốc chạy kẻ địch",
		["passive_sunfire_aura"] = "Thiêu đốt kẻ địch xung quanh 48 sát thương phép/giây",
		["passive_magic_barrier"] = "Tạo lớp khiên phép chặn 260 sát thương mỗi 12s",
		["passive_sprint_boost"] = "Tăng thêm 12% tốc chạy khi tung chiêu",
		["passive_stasis_guard"] = "Khi máu < 25%, nhận Khiên Băng 350 máu (CD 25s)",
		["passive_team_aegis"] = "Hào quang +15 Giáp/Kháng phép & khiên hộ mệnh",
		["passive_revive_angel"] = "Khi nhận sát thương chí tử, hồi 40% Máu (CD 45s)",
		["passive_vamp_frenzy"] = "Hồi thêm 15% máu từ sát thương kỹ năng & 8% đòn đánh",
		["passive_dragon_slayer"] = "[Đồ Thính Đỏ] Đòn đánh & chiêu đốt thêm 6% Máu tối đa",
		["active_group_heal"] = "Hồi ngay 280 HP & tăng 15% tốc chạy trong 1.5s",
		["active_mana_potion"] = "Hồi ngay 60 MP & giảm 2s hồi chiêu kỹ năng Q/E/R",
		["active_speed_scroll"] = "Tăng 40% Tốc chạy trong 4.5s",
		["active_shield_ward"] = "Tạo lớp Giáp Ảo (Khiên) chắn 340 sát thương",
		["active_tactical_scroll"] = "Hồi 150 HP + 35 MP, tạo 180 Giáp Ảo, +25% Tốc chạy & -3s hồi chiêu",
		["active_stealth_pot"] = "Ngụy trang bán tàng hình & +25% Tốc chạy 3.5s"
	};

	private static readonly Dictionary<string, Color> TagColors = new()
	{
		["ATK"] = new Color(0.98f, 0.38f, 0.38f),
		["DEF"] = new Color(0.26f, 0.74f, 1.00f),
		["MAG"] = new Color(0.80f, 0.46f, 1.00f),
		["UTL"] = new Color(0.26f, 0.90f, 0.56f)
	};

	private static readonly Dictionary<string, (string Tag, string Kind)> ItemShortTags = new(StringComparer.OrdinalIgnoreCase)
	{
		["wpn_crit_t2"] = ("CHÍ MẠNG XẠ THỦ", "ATK"),
		["wpn_lethality_t2"] = ("SÁT LỰC ĐẤU SĨ", "ATK"),
		["wpn_staff_t2"] = ("SỨC MẠNH PHÉP", "MAG"),
		["wpn_crit_antiheal_t4"] = ("GIẢM HỒI MÁU", "ATK"),
		["wpn_crit_pierce_t4"] = ("XUYÊN GIÁP %", "ATK"),
		["wpn_leth_execute_t4"] = ("KẾT LIỄU MÁU THẤP", "ATK"),
		["wpn_leth_pierce_t4"] = ("XUYÊN GIÁP %", "ATK"),
		["wpn_staff_burst_t4"] = ("SỐC SÁT THƯƠNG", "MAG"),
		["wpn_staff_antiheal_t4"] = ("GIẢM HỒI MÁU", "MAG"),
		["arm_phys_t2"] = ("GIÁP VẬT LÝ", "DEF"),
		["arm_mres_t2"] = ("KHÁNG PHÉP", "MAG"),
		["arm_hpcdr_t2"] = ("MÁU & HỒI CHIÊU", "UTL"),
		["arm_thorn_t4"] = ("PHẢN SÁT THƯƠNG", "DEF"),
		["arm_frost_t4"] = ("LÀM CHẬM ĐỊCH", "DEF"),
		["arm_sunfire_t4"] = ("ĐỐT XUNG QUANH", "ATK"),
		["arm_mbarrier_t4"] = ("KHIÊN CHỐNG PHÉP", "MAG"),
		["bot_atk_t2"] = ("TỐC CHẠY & CÔNG", "ATK"),
		["bot_magic_t2"] = ("TỐC CHẠY & PHÉP", "MAG"),
		["bot_cdr_t2"] = ("GIẢM HỒI CHIÊU", "DEF"),
		["bot_tank_t2"] = ("SONG GIÁP CỨNG", "DEF"),
		["acc_vamp_t2"] = ("HÚT MÁU GIAO TRANH", "ATK"),
		["acc_burst_t2"] = ("DỒN CHIÊU NHANH", "MAG"),
		["acc_guard_t2"] = ("PHÒNG THỦ BỀN BỈ", "DEF"),
		["acc_aura_t2"] = ("HỖ TRỢ HỒI CHIÊU", "UTL"),
		["acc_vamp_t4"] = ("CUỒNG NỘ HÚT MÁU", "ATK"),
		["acc_stasis_t4"] = ("KHIÊN BĂNG CỨU MẠNG", "DEF"),
		["acc_aegis_t4"] = ("KHIÊN ĐỒNG ĐỘI", "UTL"),
		["acc_revive_t4"] = ("HỒI SINH TẠI CHỖ", "UTL")
	};

	private readonly Dictionary<string, HybridItemDefinition> _items = new(StringComparer.OrdinalIgnoreCase);
	private bool _loaded;

	public void EnsureLoaded()
	{
		if (_loaded) return;
		_loaded = true;
		_items.Clear();

		if (!FileAccess.FileExists(ItemsJsonPath))
		{
			GD.PushError($"[HybridItemDatabase] Khong tim thay {ItemsJsonPath}");
			return;
		}

		string json = FileAccess.GetFileAsString(ItemsJsonPath);
		var options = new JsonSerializerOptions { PropertyNameCaseInsensitive = true };
		Dictionary<string, HybridItemDefinition> parsed = JsonSerializer.Deserialize<Dictionary<string, HybridItemDefinition>>(json, options);
		if (parsed == null) return;

		foreach (var kv in parsed)
		{
			kv.Value.Id = kv.Key;
			_items[kv.Key] = kv.Value;
		}
	}

	public HybridItemDefinition GetItem(string itemId)
	{
		EnsureLoaded();
		if (string.IsNullOrEmpty(itemId)) return null;
		return _items.TryGetValue(itemId, out HybridItemDefinition def) ? def : null;
	}

	public List<string> GetBranchSiblings(string itemId)
	{
		EnsureLoaded();
		var result = new List<string>();
		HybridItemDefinition def = GetItem(itemId);
		if (def == null || string.IsNullOrEmpty(def.BranchGroup)) return result;

		foreach (var kv in _items)
		{
			if (!string.Equals(kv.Key, itemId, StringComparison.OrdinalIgnoreCase) &&
				string.Equals(kv.Value.BranchGroup, def.BranchGroup, StringComparison.OrdinalIgnoreCase))
			{
				result.Add(kv.Key);
			}
		}
		return result;
	}

	public static Color GetTierColor(int tier) => TierColors.TryGetValue(tier, out Color col) ? col : TierColors[1];

	public static string GetTierName(int tier) => TierNames.TryGetValue(tier, out string name) ? name : $"T{tier}";

	public static string GetPassiveDescription(string passiveId)
	{
		if (string.IsNullOrEmpty(passiveId)) return string.Empty;
		return PassiveDescriptions.TryGetValue(passiveId, out string desc) ? desc : passiveId;
	}

	public ShortTagInfo GetShortTagInfo(string itemId)
	{
		if (!string.IsNullOrEmpty(itemId) && ItemShortTags.TryGetValue(itemId, out var entry))
		{
			Color c = TagColors.TryGetValue(entry.Kind, out Color mapped) ? mapped : TagColors["DEF"];
			return new ShortTagInfo(entry.Tag, c);
		}
		HybridItemDefinition d = GetItem(itemId);
		return (d?.Category ?? "WEAPON") switch
		{
			"WEAPON" => new ShortTagInfo("TĂNG SÁT THƯƠNG", TagColors["ATK"]),
			"ARMOR" => new ShortTagInfo("TĂNG CHỐNG CHỊU", TagColors["DEF"]),
			"BOOTS" => new ShortTagInfo("TĂNG CƠ ĐỘNG", TagColors["DEF"]),
			"ACCESSORY" => new ShortTagInfo("HIỆU ỨNG CHIẾN THUẬT", TagColors["UTL"]),
			_ => new ShortTagInfo("VẬT PHẨM", TagColors["UTL"])
		};
	}

	public static string ClassToRoleCode(HeroClassType classType) => classType switch
	{
		HeroClassType.Warrior => "TOP",
		HeroClassType.Mage => "MID",
		HeroClassType.Assassin => "JG",
		HeroClassType.Archer => "AD",
		_ => "MID"
	};

	public static bool IsMagicClass(HeroClassType classType) => classType == HeroClassType.Mage;

	public static string SummarizeStats(IEnumerable<HybridStatMod> mods)
	{
		var parts = new List<string>();
		if (mods == null) return string.Empty;

		foreach (HybridStatMod m in mods)
		{
			string label = m.Stat switch
			{
				"ADAPTIVE_POWER" => "ThíchỨng",
				"ATTACK" => "CôngVL",
				"MAGIC_POWER" => "Phép",
				"MAX_HP" => "HP",
				"ARMOR" => "Giáp",
				"MAGIC_RES" => "Kháng",
				"MOVE_SPEED" => "TốcChạy",
				"CRIT_RATE" => "ChíMạng",
				"CDR" => "CDR",
				"LIFESTEAL" => "HútMáu",
				_ => m.Stat
			};
			if (m.Stat is "CRIT_RATE" or "CDR" or "LIFESTEAL")
				parts.Add($"+{Mathf.RoundToInt(m.Value * 100f)}% {label}");
			else
				parts.Add($"+{(int)m.Value} {label}");
		}
		return string.Join(", ", parts);
	}
}
