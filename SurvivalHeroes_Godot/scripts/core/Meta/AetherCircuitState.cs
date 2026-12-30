using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Godot3DArena.Core;

public enum AetherGemBranch
{
	Attack,
	Magic,
	Defense
}

public sealed record AetherGemDefinition(
	string Id,
	string Name,
	string TierRoman,
	string ShortLabel,
	string EffectSummary,
	AetherGemBranch Branch,
	int PowerLevel,
	int MagicDamage = 0,
	int PhysicalDamage = 0,
	float CooldownReductionPct = 0f,
	int MaxHp = 0,
	float CritChancePct = 0f,
	float MoveSpeedPct = 0f,
	string UpgradeToId = null,
	int CraftCost = 2,
	string IconPath = null);

public sealed record AetherCoreDefinition(
	string Id,
	string Title,
	string Description,
	string IconPath = null);

public readonly record struct AetherTotalStats(
	int CircuitLevel,
	int MaxCircuitLevel,
	int MagicDamage,
	int PhysicalDamage,
	float CooldownReductionPct,
	int MaxHp,
	float CritChancePct,
	float MoveSpeedPct);

public sealed class AetherPageData
{
	public string PageName { get; }
	public string CoreId { get; set; }
	public string[] SlotGemIds { get; }

	public AetherPageData(string pageName, string coreId, string[] initialSlots)
	{
		PageName = string.IsNullOrWhiteSpace(pageName) ? "Trang Mạch" : pageName;
		CoreId = string.IsNullOrWhiteSpace(coreId) ? "set_day_chuyen" : coreId;
		SlotGemIds = new string[AetherCircuitState.SlotCount];

		for (int i = 0; i < SlotGemIds.Length; i++)
		{
			string val = (initialSlots != null && i < initialSlots.Length) ? initialSlots[i] : string.Empty;
			SlotGemIds[i] = string.IsNullOrWhiteSpace(val) ? string.Empty : val.Trim();
		}
	}

	public AetherPageData Clone() => new(PageName, CoreId, SlotGemIds);
}

// --- DTO dung System.Text.Json khop chinh xac cau truc luu len Talo Cloud Saves ---
internal sealed class AetherSavePayloadDto
{
	[JsonPropertyName("active_page")]
	public int ActivePage { get; set; }

	[JsonPropertyName("gem_inventory")]
	public Dictionary<string, int> GemInventory { get; set; } = new();

	[JsonPropertyName("pages")]
	public List<AetherPageDto> Pages { get; set; } = new();
}

internal sealed class AetherPageDto
{
	[JsonPropertyName("name")]
	public string Name { get; set; } = string.Empty;

	[JsonPropertyName("core_id")]
	public string CoreId { get; set; } = string.Empty;

	[JsonPropertyName("slots")]
	public List<string> Slots { get; set; } = new();
}

/// <summary>
/// Singleton quan ly du lieu Mach Aether (Pure C# + System.Text.Json):
/// - Chi luu ID & so luong (active_page, gem_inventory, pages[name, core_id, slots]) len Talo Cloud Saves.
/// - Tu dong tinh toan TONG THUOC TINH & Cap Mach tai Godot tu bang cau hinh ngoc trung tam (khong luu len server).
/// - Ho tro kho ngoc + Ghep ngoc (tru nguyen lieu cap thap, cong ngoc cap cao).
/// </summary>
public sealed class AetherCircuitState
{
	public const int SlotCount = 12;
	public const int MaxCircuitLevel = 60;

	public static AetherCircuitState Instance { get; } = new();

	public event Action StateReloaded;

	public IReadOnlyList<AetherGemDefinition> GemCatalog { get; }
	public IReadOnlyList<AetherCoreDefinition> CoreCatalog { get; }
	public int ActivePageIndex { get; private set; }

	private readonly Dictionary<string, AetherGemDefinition> _gemsById;
	private readonly Dictionary<string, AetherCoreDefinition> _coresById;
	private readonly Dictionary<string, int> _savedInventory;
	private readonly List<AetherPageData> _savedPages;

	private static readonly JsonSerializerOptions JsonOptions = new()
	{
		WriteIndented = false,
		PropertyNameCaseInsensitive = true
	};

	private AetherCircuitState()
	{
		// Bang cau hinh chi so ngoc trung tam da can bang 1:1 voi chi so tuong & gioi han tran (12 o x Bac V = Cap Mach 60)
		GemCatalog = new List<AetherGemDefinition>
		{
			// 1. Ngoc Mau (menh_1..5) — Max 12 o V = +660 HP (~90-115% HP goc)
			new("menh_1", "Ngọc Máu I", "I", "MÁU\nI", "+12 Máu tối đa", AetherGemBranch.Defense, 1, MaxHp: 12, UpgradeToId: "menh_2", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/menh_1.png"),
			new("menh_2", "Ngọc Máu II", "II", "MÁU\nII", "+20 Máu tối đa", AetherGemBranch.Defense, 2, MaxHp: 20, UpgradeToId: "menh_3", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/menh_2.png"),
			new("menh_3", "Ngọc Máu III", "III", "MÁU\nIII", "+30 Máu tối đa", AetherGemBranch.Defense, 3, MaxHp: 30, UpgradeToId: "menh_4", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/menh_3.png"),
			new("menh_4", "Ngọc Máu IV", "IV", "MÁU\nIV", "+42 Máu tối đa", AetherGemBranch.Defense, 4, MaxHp: 42, UpgradeToId: "menh_5", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/menh_4.png"),
			new("menh_5", "Ngọc Máu V", "V", "MÁU\nV", "+55 Máu tối đa", AetherGemBranch.Defense, 5, MaxHp: 55, IconPath: "res://assets/ui/icons/gems/menh_5.png"),

			// 2. Ngoc Cong Vat Ly (vatly_1..5) — Max 12 o V = +72 ATK
			new("vatly_1", "Ngọc Công Vật Lý I", "I", "CÔNG\nI", "+1 Công vật lý", AetherGemBranch.Attack, 1, PhysicalDamage: 1, UpgradeToId: "vatly_2", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/vatly_1.png"),
			new("vatly_2", "Ngọc Công Vật Lý II", "II", "CÔNG\nII", "+2 Công vật lý", AetherGemBranch.Attack, 2, PhysicalDamage: 2, UpgradeToId: "vatly_3", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/vatly_2.png"),
			new("vatly_3", "Ngọc Công Vật Lý III", "III", "CÔNG\nIII", "+3 Công vật lý", AetherGemBranch.Attack, 3, PhysicalDamage: 3, UpgradeToId: "vatly_4", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/vatly_3.png"),
			new("vatly_4", "Ngọc Công Vật Lý IV", "IV", "CÔNG\nIV", "+4 Công vật lý", AetherGemBranch.Attack, 4, PhysicalDamage: 4, UpgradeToId: "vatly_5", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/vatly_4.png"),
			new("vatly_5", "Ngọc Công Vật Lý V", "V", "CÔNG\nV", "+6 Công vật lý", AetherGemBranch.Attack, 5, PhysicalDamage: 6, IconPath: "res://assets/ui/icons/gems/vatly_5.png"),

			// 3. Ngoc Toc Chay (gio_1..5) — Max 12 o V = +19.2% Toc chay
			new("gio_1", "Ngọc Tốc Chạy I", "I", "TỐC\nI", "+0.4% Tốc độ chạy", AetherGemBranch.Defense, 1, MoveSpeedPct: 0.4f, UpgradeToId: "gio_2", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/gio_1.png"),
			new("gio_2", "Ngọc Tốc Chạy II", "II", "TỐC\nII", "+0.7% Tốc độ chạy", AetherGemBranch.Defense, 2, MoveSpeedPct: 0.7f, UpgradeToId: "gio_3", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/gio_2.png"),
			new("gio_3", "Ngọc Tốc Chạy III", "III", "TỐC\nIII", "+1% Tốc độ chạy", AetherGemBranch.Defense, 3, MoveSpeedPct: 1.0f, UpgradeToId: "gio_4", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/gio_3.png"),
			new("gio_4", "Ngọc Tốc Chạy IV", "IV", "TỐC\nIV", "+1.3% Tốc độ chạy", AetherGemBranch.Defense, 4, MoveSpeedPct: 1.3f, UpgradeToId: "gio_5", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/gio_4.png"),
			new("gio_5", "Ngọc Tốc Chạy V", "V", "TỐC\nV", "+1.6% Tốc độ chạy", AetherGemBranch.Defense, 5, MoveSpeedPct: 1.6f, IconPath: "res://assets/ui/icons/gems/gio_5.png"),

			// 4. Ngoc Giam Hoi Chieu (tg_1..5) — Max 12 o V = -30% CDR (duoi tran 45%)
			new("tg_1", "Ngọc Hồi Chiêu I", "I", "HC\nI", "-0.5% Hồi chiêu", AetherGemBranch.Magic, 1, CooldownReductionPct: 0.5f, UpgradeToId: "tg_2", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/tg_1.png"),
			new("tg_2", "Ngọc Hồi Chiêu II", "II", "HC\nII", "-1% Hồi chiêu", AetherGemBranch.Magic, 2, CooldownReductionPct: 1.0f, UpgradeToId: "tg_3", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/tg_2.png"),
			new("tg_3", "Ngọc Hồi Chiêu III", "III", "HC\nIII", "-1.5% Hồi chiêu", AetherGemBranch.Magic, 3, CooldownReductionPct: 1.5f, UpgradeToId: "tg_4", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/tg_3.png"),
			new("tg_4", "Ngọc Hồi Chiêu IV", "IV", "HC\nIV", "-2% Hồi chiêu", AetherGemBranch.Magic, 4, CooldownReductionPct: 2.0f, UpgradeToId: "tg_5", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/tg_4.png"),
			new("tg_5", "Ngọc Hồi Chiêu V", "V", "HC\nV", "-2.5% Hồi chiêu", AetherGemBranch.Magic, 5, CooldownReductionPct: 2.5f, IconPath: "res://assets/ui/icons/gems/tg_5.png"),

			// 5. Ngoc Ti Le Bao Kich (hoa_1..5) — Max 12 o V = +42% Crit
			new("hoa_1", "Ngọc Bạo Kích I", "I", "BẠO\nI", "+0.5% Bạo kích", AetherGemBranch.Attack, 1, CritChancePct: 0.5f, UpgradeToId: "hoa_2", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/hoa_1.png"),
			new("hoa_2", "Ngọc Bạo Kích II", "II", "BẠO\nII", "+1% Bạo kích", AetherGemBranch.Attack, 2, CritChancePct: 1.0f, UpgradeToId: "hoa_3", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/hoa_2.png"),
			new("hoa_3", "Ngọc Bạo Kích III", "III", "BẠO\nIII", "+1.5% Bạo kích", AetherGemBranch.Attack, 3, CritChancePct: 1.5f, UpgradeToId: "hoa_4", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/hoa_3.png"),
			new("hoa_4", "Ngọc Bạo Kích IV", "IV", "BẠO\nIV", "+2.5% Bạo kích", AetherGemBranch.Attack, 4, CritChancePct: 2.5f, UpgradeToId: "hoa_5", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/hoa_4.png"),
			new("hoa_5", "Ngọc Bạo Kích V", "V", "BẠO\nV", "+3.5% Bạo kích", AetherGemBranch.Attack, 5, CritChancePct: 3.5f, IconPath: "res://assets/ui/icons/gems/hoa_5.png"),

			// 6. Ngoc Phep (set_1..5) — Max 12 o V = +132 AP (~1.8x ATK khop ty le ADAPTIVE_POWER)
			new("set_1", "Ngọc Phép I", "I", "PHÉP\nI", "+2 Sát thương phép", AetherGemBranch.Magic, 1, MagicDamage: 2, UpgradeToId: "set_2", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/set_1.png"),
			new("set_2", "Ngọc Phép II", "II", "PHÉP\nII", "+4 Sát thương phép", AetherGemBranch.Magic, 2, MagicDamage: 4, UpgradeToId: "set_3", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/set_2.png"),
			new("set_3", "Ngọc Phép III", "III", "PHÉP\nIII", "+6 Sát thương phép", AetherGemBranch.Magic, 3, MagicDamage: 6, UpgradeToId: "set_4", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/set_3.png"),
			new("set_4", "Ngọc Phép IV", "IV", "PHÉP\nIV", "+8 Sát thương phép", AetherGemBranch.Magic, 4, MagicDamage: 8, UpgradeToId: "set_5", CraftCost: 2, IconPath: "res://assets/ui/icons/gems/set_4.png"),
			new("set_5", "Ngọc Phép V", "V", "PHÉP\nV", "+11 Sát thương phép", AetherGemBranch.Magic, 5, MagicDamage: 11, IconPath: "res://assets/ui/icons/gems/set_5.png")
		};

		_gemsById = GemCatalog.ToDictionary(g => g.Id, StringComparer.OrdinalIgnoreCase);

		CoreCatalog = new List<AetherCoreDefinition>
		{
			new("set_day_chuyen", "LÕI: SÉT DÂY CHUYỀN", "Đánh thường lan tia sét sang 2 mục tiêu", "res://assets/ui/icons/cores/set_day_chuyen.png"),
			new("hoa_bao_no", "LÕI: HỎA BẠO NỔ", "Đòn chí mạng tạo vụ nổ lửa gây sát thương vùng", "res://assets/ui/icons/cores/hoa_bao_no.png"),
			new("khien_aether", "LÕI: KHIÊN AETHER", "Mỗi 12 giây tạo lớp giáp hấp thụ 15% máu tối đa", "res://assets/ui/icons/cores/khien_aether.png")
		};

		_coresById = CoreCatalog.ToDictionary(c => c.Id, StringComparer.OrdinalIgnoreCase);

		// Kho ngoc mac dinh du 6 dong x 5 cap de nguoi choi xem, lap va ghep ngay
		_savedInventory = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase)
		{
			["menh_1"] = 2, ["menh_2"] = 2, ["menh_3"] = 2, ["menh_4"] = 2, ["menh_5"] = 1,
			["vatly_1"] = 2, ["vatly_2"] = 2, ["vatly_3"] = 2, ["vatly_4"] = 2, ["vatly_5"] = 1,
			["gio_1"] = 2, ["gio_2"] = 2, ["gio_3"] = 2, ["gio_4"] = 2, ["gio_5"] = 1,
			["tg_1"] = 2, ["tg_2"] = 2, ["tg_3"] = 2, ["tg_4"] = 2, ["tg_5"] = 1,
			["hoa_1"] = 2, ["hoa_2"] = 2, ["hoa_3"] = 2, ["hoa_4"] = 2, ["hoa_5"] = 1,
			["set_1"] = 2, ["set_2"] = 2, ["set_3"] = 2, ["set_4"] = 2, ["set_5"] = 3
		};

		// 3 Trang mach mac dinh (o trong dung "" theo dung spec JSON)
		_savedPages = new List<AetherPageData>
		{
			new("Trang 1: Pháp Sư", "set_day_chuyen", new[]
			{
				"", "hoa_4", "hoa_4", "set_5",
				"set_5", "set_5", "tg_4", "",
				"menh_4", "menh_4", "gio_3", "tg_4"
			}),
			new("Trang 2: Đấu Sĩ", "hoa_bao_no", new[]
			{
				"vatly_4", "vatly_4", "hoa_4", "gio_3",
				"tg_4", "vatly_5", "", "",
				"menh_4", "menh_4", "gio_3", "hoa_4"
			}),
			new("Trang 3: Sát Thủ", "khien_aether", new[]
			{
				"vatly_4", "hoa_4", "hoa_4", "gio_3",
				"tg_4", "tg_4", "vatly_5", "",
				"gio_3", "menh_4", "", "set_5"
			})
		};

		// Tu dong nap ban luu Mach Aether cuc bo (neu co) de vao tran ngay tu Lobby van ap dung dung trang ngoc da luu
		if (LocalJsonStorage.TryReadText("user://aether_circuit_local.json", out string savedJson) &&
			!string.IsNullOrWhiteSpace(savedJson))
		{
			TryLoadFromJson(savedJson);
		}
	}

	public int PageCount => _savedPages.Count;

	public string GetPageName(int pageIndex)
	{
		if (pageIndex < 0 || pageIndex >= _savedPages.Count) return _savedPages[0].PageName;
		return _savedPages[pageIndex].PageName;
	}

	public AetherPageData GetWorkingCopy(int pageIndex)
	{
		int safeIndex = Math.Clamp(pageIndex, 0, _savedPages.Count - 1);
		return _savedPages[safeIndex].Clone();
	}

	public Dictionary<string, int> GetInventoryWorkingCopy()
	{
		return new Dictionary<string, int>(_savedInventory, StringComparer.OrdinalIgnoreCase);
	}

	/// <summary>
	/// Cong/tru truc tiep 1 loai ngoc trong kho chinh thuc (dung khi mua tu Cua Hang, mo Ruong hoac Cho Dau Gia).
	/// </summary>
	public bool TryAdjustSavedGem(string gemId, int delta)
	{
		if (string.IsNullOrWhiteSpace(gemId) || !_gemsById.ContainsKey(gemId))
		{
			return false;
		}

		int current = GetGemCount(_savedInventory, gemId);
		if (current + delta < 0)
		{
			return false;
		}

		_savedInventory[gemId] = current + delta;
		StateReloaded?.Invoke();
		return true;
	}

	public int GetSavedGemCount(string gemId)
	{
		return GetGemCount(_savedInventory, gemId);
	}

	public int GetGemCount(Dictionary<string, int> inventory, string gemId)
	{
		if (inventory == null || string.IsNullOrWhiteSpace(gemId)) return 0;
		return inventory.TryGetValue(gemId, out int count) ? Math.Max(0, count) : 0;
	}

	public bool TryEquipGem(
		AetherPageData page,
		Dictionary<string, int> workingInventory,
		int slotIndex,
		string newGemId,
		out string message)
	{
		message = string.Empty;
		if (page == null || workingInventory == null || slotIndex < 0 || slotIndex >= SlotCount)
		{
			message = "Ổ ngọc không hợp lệ.";
			return false;
		}

		AetherGemDefinition newGem = FindGem(newGemId);
		if (newGem == null)
		{
			message = "Không tìm thấy loại ngọc này.";
			return false;
		}

		string oldGemId = page.SlotGemIds[slotIndex];
		if (string.Equals(oldGemId, newGem.Id, StringComparison.OrdinalIgnoreCase))
		{
			message = $"Ổ #{slotIndex + 1} đang lắp sẵn {newGem.Name}.";
			return false;
		}

		int available = GetGemCount(workingInventory, newGem.Id);
		if (available <= 0)
		{
			message = $"Kho đã hết {newGem.Name} (0 viên) — hãy tháo ở ô khác hoặc Ghép Ngọc.";
			return false;
		}

		// Hoan tra vien cu ve kho (neu co)
		if (!string.IsNullOrEmpty(oldGemId))
		{
			workingInventory[oldGemId] = GetGemCount(workingInventory, oldGemId) + 1;
		}

		// Tru 1 vien moi tu kho va lap vao o
		workingInventory[newGem.Id] = available - 1;
		page.SlotGemIds[slotIndex] = newGem.Id;

		message = $"Đã lắp {newGem.Name} vào ổ #{slotIndex + 1} (còn {workingInventory[newGem.Id]} trong kho).";
		return true;
	}

	public bool TryUnequipGem(
		AetherPageData page,
		Dictionary<string, int> workingInventory,
		int slotIndex,
		out string message)
	{
		message = string.Empty;
		if (page == null || workingInventory == null || slotIndex < 0 || slotIndex >= SlotCount)
		{
			return false;
		}

		string currentId = page.SlotGemIds[slotIndex];
		if (string.IsNullOrEmpty(currentId))
		{
			return false;
		}

		AetherGemDefinition removed = FindGem(currentId);
		workingInventory[currentId] = GetGemCount(workingInventory, currentId) + 1;
		page.SlotGemIds[slotIndex] = string.Empty;

		message = $"Đã tháo {removed?.Name ?? currentId} về kho (hiện có {workingInventory[currentId]}).";
		return true;
	}

	/// <summary>
	/// Luong GHEP NGOC: kiem tra du nguyen lieu -> tru ngoc cap thap -> cong ngoc cap cao vao kho.
	/// </summary>
	public bool TryCraftGem(
		Dictionary<string, int> workingInventory,
		string sourceGemId,
		out AetherGemDefinition craftedGem,
		out string message)
	{
		craftedGem = null;
		AetherGemDefinition source = FindGem(sourceGemId);
		if (source == null)
		{
			message = "Hãy chọn một viên ngọc trong kho để ghép lên bậc cao hơn.";
			return false;
		}

		if (string.IsNullOrWhiteSpace(source.UpgradeToId))
		{
			message = $"{source.Name} đã đạt bậc tối đa (Bậc V), không thể ghép thêm.";
			return false;
		}

		AetherGemDefinition target = FindGem(source.UpgradeToId);
		if (target == null)
		{
			message = $"Chưa có công thức ghép cho {source.Name}.";
			return false;
		}

		int owned = GetGemCount(workingInventory, source.Id);
		if (owned < source.CraftCost)
		{
			message = $"Cần {source.CraftCost} viên {source.Name} để ghép thành {target.Name} (hiện có: {owned}).";
			return false;
		}

		workingInventory[source.Id] = owned - source.CraftCost;
		workingInventory[target.Id] = GetGemCount(workingInventory, target.Id) + 1;

		craftedGem = target;
		message = $"Ghép thành công: -{source.CraftCost} {source.Name} → +1 {target.Name}!";
		return true;
	}

	public string FindFirstCraftableGemId(Dictionary<string, int> inventory)
	{
		foreach (AetherGemDefinition gem in GemCatalog)
		{
			if (!string.IsNullOrWhiteSpace(gem.UpgradeToId) && GetGemCount(inventory, gem.Id) >= gem.CraftCost)
			{
				return gem.Id;
			}
		}

		return null;
	}

	/// <summary>
	/// Luu trang dang chinh sua + kho ngoc vao trang thai chinh thuc (chuan bi day JSON len Talo).
	/// </summary>
	public void CommitState(int pageIndex, AetherPageData workingPage, Dictionary<string, int> workingInventory)
	{
		if (workingPage != null)
		{
			int safeIndex = Math.Clamp(pageIndex, 0, _savedPages.Count - 1);
			_savedPages[safeIndex] = workingPage.Clone();
			ActivePageIndex = safeIndex;
		}

		if (workingInventory != null)
		{
			_savedInventory.Clear();
			foreach (KeyValuePair<string, int> kv in workingInventory)
			{
				if (_gemsById.ContainsKey(kv.Key) && kv.Value >= 0)
				{
					_savedInventory[kv.Key] = kv.Value;
				}
			}
		}
	}

	public AetherGemDefinition FindGem(string gemId)
	{
		if (string.IsNullOrWhiteSpace(gemId)) return null;
		return _gemsById.TryGetValue(gemId, out AetherGemDefinition gem) ? gem : null;
	}

	public AetherCoreDefinition GetCoreById(string coreId)
	{
		if (!string.IsNullOrWhiteSpace(coreId) && _coresById.TryGetValue(coreId, out AetherCoreDefinition core))
		{
			return core;
		}

		return CoreCatalog[0];
	}

	public AetherCoreDefinition GetNextCore(string currentCoreId)
	{
		int idx = 0;
		for (int i = 0; i < CoreCatalog.Count; i++)
		{
			if (string.Equals(CoreCatalog[i].Id, currentCoreId, StringComparison.OrdinalIgnoreCase))
			{
				idx = i;
				break;
			}
		}

		return CoreCatalog[(idx + 1) % CoreCatalog.Count];
	}

	/// <summary>
	/// Tinh TONG THUOC TINH & Cap Mach cuc bo tu ID ngoc (KHONG luu tong chi so len Talo).
	/// </summary>
	public AetherTotalStats CalculateStats(AetherPageData page)
	{
		if (page == null)
		{
			return new AetherTotalStats(0, MaxCircuitLevel, 0, 0, 0, 0, 0, 0);
		}

		int level = 0;
		int magicDamage = 0;
		int physicalDamage = 0;
		float cdr = 0f;
		int maxHp = 0;
		float crit = 0f;
		float speed = 0f;

		foreach (string gemId in page.SlotGemIds)
		{
			AetherGemDefinition gem = FindGem(gemId);
			if (gem == null) continue;

			level += gem.PowerLevel;
			magicDamage += gem.MagicDamage;
			physicalDamage += gem.PhysicalDamage;
			cdr += gem.CooldownReductionPct;
			maxHp += gem.MaxHp;
			crit += gem.CritChancePct;
			speed += gem.MoveSpeedPct;
		}

		return new AetherTotalStats(
			Math.Min(level, MaxCircuitLevel),
			MaxCircuitLevel,
			magicDamage,
			physicalDamage,
			MathF.Round(cdr, 1),
			maxHp,
			MathF.Round(crit, 1),
			MathF.Round(speed, 1));
	}

	/// <summary>
	/// Dong goi dung cau truc JSON nhe (chi active_page, gem_inventory, pages[name, core_id, slots]) de gui Talo Cloud Saves.
	/// </summary>
	public string SerializeToJson()
	{
		var payload = new AetherSavePayloadDto
		{
			ActivePage = ActivePageIndex,
			GemInventory = new Dictionary<string, int>(_savedInventory, StringComparer.OrdinalIgnoreCase),
			Pages = _savedPages.Select(p => new AetherPageDto
			{
				Name = p.PageName,
				CoreId = p.CoreId,
				Slots = p.SlotGemIds.Select(s => s ?? string.Empty).ToList()
			}).ToList()
		};

		return JsonSerializer.Serialize(payload, JsonOptions);
	}

	/// <summary>
	/// Doc lai JSON tu Talo Cloud Saves vao trang thai game va bao UI cap nhat.
	/// </summary>
	public bool TryLoadFromJson(string json)
	{
		if (string.IsNullOrWhiteSpace(json)) return false;

		try
		{
			AetherSavePayloadDto payload = JsonSerializer.Deserialize<AetherSavePayloadDto>(json, JsonOptions);
			if (payload == null || payload.Pages == null || payload.Pages.Count == 0)
			{
				return false;
			}

			if (payload.GemInventory != null && payload.GemInventory.Count > 0)
			{
				_savedInventory.Clear();
				foreach (KeyValuePair<string, int> kv in payload.GemInventory)
				{
					if (_gemsById.ContainsKey(kv.Key))
					{
						_savedInventory[kv.Key] = Math.Max(0, kv.Value);
					}
				}

				// Tuong thich ban save cu chua co du 6 dong ngoc x 5 cap
				foreach (AetherGemDefinition gem in GemCatalog)
				{
					if (!_savedInventory.ContainsKey(gem.Id))
					{
						_savedInventory[gem.Id] = gem.PowerLevel >= 5 ? 1 : 2;
					}
				}
			}

			_savedPages.Clear();
			foreach (AetherPageDto pageDto in payload.Pages)
			{
				string safeCoreId = _coresById.ContainsKey(pageDto.CoreId ?? string.Empty)
					? pageDto.CoreId
					: CoreCatalog[0].Id;

				string[] slots = new string[SlotCount];
				for (int i = 0; i < SlotCount; i++)
				{
					string rawId = (pageDto.Slots != null && i < pageDto.Slots.Count) ? pageDto.Slots[i] : string.Empty;
					slots[i] = (!string.IsNullOrWhiteSpace(rawId) && _gemsById.ContainsKey(rawId)) ? rawId : string.Empty;
				}

				_savedPages.Add(new AetherPageData(pageDto.Name, safeCoreId, slots));
			}

			ActivePageIndex = Math.Clamp(payload.ActivePage, 0, _savedPages.Count - 1);
			StateReloaded?.Invoke();
			return true;
		}
		catch
		{
			return false;
		}
	}
}
