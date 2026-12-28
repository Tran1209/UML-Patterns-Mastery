using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Godot3DArena.Core;

public enum HeroClassType
{
	Warrior,
	Mage,
	Assassin,
	Archer
}

public sealed record HeroSkillDefinition(
	string Code,
	string Name,
	string ShortLabel,
	string Description,
	string AccentColorHex);

public sealed record HeroClassDefinition(
	HeroClassType ClassType,
	string Id,
	string VietnameseName,
	string EnglishName,
	string EmblemCode,
	string Description,
	int Attack,
	int Defense,
	int Speed,
	int Difficulty,
	int Magic,
	bool Has3DModel,
	string AccentColorHex,
	IReadOnlyList<HeroSkillDefinition> Skills);

internal sealed class HeroSelectSaveDto
{
	[JsonPropertyName("selected_class")]
	public string SelectedClass { get; set; } = "mage";

	[JsonPropertyName("hero_name")]
	public string HeroName { get; set; } = string.Empty;
}

/// <summary>
/// Singleton Pure C# quan ly danh muc 4 class Nhan Vat, lua chon hien tai va ten nhan vat.
/// Chi Phap Su (Mage) da co model 3D; cac class con lai Has3DModel = false (bo trong phan model o giua).
/// </summary>
public sealed class HeroSelectState
{
	public const string LocalSavePath = "user://hero_select_local.json";

	public static HeroSelectState Instance { get; } = new();

	public event Action SelectionChanged;

	public IReadOnlyList<HeroClassDefinition> Catalog { get; }
	public HeroClassType SelectedClass { get; private set; } = HeroClassType.Mage;
	public string CharacterName { get; private set; } = "Trung Kiên";

	private readonly Dictionary<HeroClassType, HeroClassDefinition> _byType;
	private readonly Dictionary<string, HeroClassDefinition> _byId;
	private readonly Random _rng = new();

	private static readonly string[] RandomHeroNames =
	{
		"KienKieu",
		"Aetherion",
		"ThienPhong",
		"HuyetKiem",
		"BachLong",
		"MinhNguyet",
		"LoiThan",
		"BaoVu",
		"KhaiHoan",
		"TinhVan",
		"HoangKim",
		"LinhAnh"
	};

	private static readonly JsonSerializerOptions JsonOptions = new()
	{
		WriteIndented = false,
		PropertyNameCaseInsensitive = true
	};

	private HeroSelectState()
	{
		Catalog = new List<HeroClassDefinition>
		{
			new(
				HeroClassType.Warrior,
				"warrior",
				"CHIẾN BINH",
				"WARRIOR",
				"CB",
				"Kẻ tiên phong dũng cảm với sức phòng ngự vượt trội và lượng máu dồi dào, sẵn sàng mở giao tranh.",
				Attack: 4,
				Defense: 5,
				Speed: 2,
				Difficulty: 2,
				Magic: 1,
				Has3DModel: false,
				AccentColorHex: "#E0A43B",
				Skills: new List<HeroSkillDefinition>
				{
					new("Q", "Trảm Xung Kích", "Kỹ năng 1", "Lao tới chém mạnh gây sát thương vật lý diện rộng trước mặt.", "#D97706"),
					new("W", "Khiên Aether", "Phòng thủ", "Kích hoạt lớp giáp hấp thụ sát thương và giảm khống chế trong 4 giây.", "#F59E0B"),
					new("E", "Huyết Chiến", "Nội tại", "Mỗi 10% máu đã mất tăng thêm giáp và tốc độ hồi phục.", "#B45309"),
					new("R", "Chấn Địa Trảm", "Tuyệt chiêu", "Nhảy lên đập kiếm xuống mặt đất gây choáng toàn bộ kẻ địch xung quanh.", "#FBBF24")
				}),
			new(
				HeroClassType.Mage,
				"mage",
				"PHÁP SƯ",
				"MAGE",
				"PS",
				"Bậc thầy điều khiển năng lượng Aether cổ đại, tung ra những đòn phép thuật tầm xa bùng nổ sát thương diện rộng.",
				Attack: 5,
				Defense: 2,
				Speed: 3,
				Difficulty: 3,
				Magic: 5,
				Has3DModel: true,
				AccentColorHex: "#38BDF8",
				Skills: new List<HeroSkillDefinition>
				{
					new("Q", "Lướt Chém Aether", "Kỹ năng 1", "Dịch chuyển ngắn về phía trước và phóng luồng năng lượng xuyên mục tiêu.", "#0284C7"),
					new("W", "Lốc Lửa Cổ Ngữ", "Kỹ năng 2", "Triệu hồi vòng xoáy lửa xoay quanh bản thân thiêu đốt quái vật lân cận.", "#F97316"),
					new("E", "Mạch Năng Lượng", "Nội tại", "Tăng sát thương phép và giảm hồi chiêu kỹ năng theo Mạch Aether.", "#38BDF8"),
					new("R", "Thiên Thạch Hủy Diệt", "Tuyệt chiêu", "Gọi mưa thiên thạch từ bầu trời giáng xuống vùng chỉ định gây sát thương cực lớn.", "#A855F7")
				}),
			new(
				HeroClassType.Assassin,
				"assassin",
				"SÁT THỦ",
				"ASSASSIN",
				"ST",
				"Bóng ma tốc độ trên chiến trường, chuyên áp sát chớp nhoáng và kết liễu mục tiêu bằng những đòn chí mạng.",
				Attack: 5,
				Defense: 2,
				Speed: 5,
				Difficulty: 4,
				Magic: 2,
				Has3DModel: false,
				AccentColorHex: "#A855F7",
				Skills: new List<HeroSkillDefinition>
				{
					new("Q", "Ảnh Đao", "Kỹ năng 1", "Phi dao bóng tối gây sát thương chí mạng và đánh dấu mục tiêu.", "#9333EA"),
					new("W", "Bước Ảo Ảnh", "Cơ động", "Tàng hình chớp nhoáng và dịch chuyển ra sau lưng kẻ địch.", "#7C3AED"),
					new("E", "Đoạt Mệnh", "Nội tại", "Đòn đánh lên kẻ địch dưới 35% máu chắc chắn gây chí mạng.", "#C026D3"),
					new("R", "Vũ Điệu Tử Thần", "Tuyệt chiêu", "Chém liên hoàn nhiều mục tiêu trong vùng ảnh hưởng với tốc độ cực nhanh.", "#E879F9")
				}),
			new(
				HeroClassType.Archer,
				"archer",
				"XẠ THỦ",
				"ARCHER",
				"XT",
				"Thiện xạ tinh anh với tầm bắn xa vượt trội, liên tục cấu rỉa và giữ khoảng cách an toàn trước kẻ thù.",
				Attack: 4,
				Defense: 2,
				Speed: 4,
				Difficulty: 3,
				Magic: 2,
				Has3DModel: false,
				AccentColorHex: "#34D399",
				Skills: new List<HeroSkillDefinition>
				{
					new("Q", "Mũi Tên Xuyên Phá", "Kỹ năng 1", "Bắn mũi tên tụ lực xuyên qua hàng ngũ kẻ địch theo đường thẳng.", "#10B981"),
					new("W", "Nhảy Lùi Né Đòn", "Cơ động", "Lộn ngược ra sau đồng thời bắn tên làm chậm kẻ địch truy đuổi.", "#059669"),
					new("E", "Ưng Nhãn", "Nội tại", "Tăng tầm đánh và tỷ lệ bạo kích khi giữ khoảng cách xa mục tiêu.", "#34D399"),
					new("R", "Mưa Tên Aether", "Tuyệt chiêu", "Bắn loạt tên dày đặc phủ kín khu vực chỉ định gây sát thương liên tục.", "#6EE7B7")
				})
		};

		_byType = Catalog.ToDictionary(c => c.ClassType);
		_byId = Catalog.ToDictionary(c => c.Id, StringComparer.OrdinalIgnoreCase);

		if (!string.IsNullOrWhiteSpace(PlayerProfileState.Instance.DisplayName))
		{
			CharacterName = PlayerProfileState.Instance.DisplayName;
		}

		if (LocalJsonStorage.TryReadText(LocalSavePath, out string savedJson))
		{
			TryLoadFromJson(savedJson);
		}
	}

	public void SaveToDisk()
	{
		LocalJsonStorage.SaveText(LocalSavePath, SerializeToJson());
	}

	public HeroClassDefinition CurrentHero => _byType[SelectedClass];

	public HeroClassDefinition GetHero(HeroClassType classType) => _byType[classType];

	public void SelectClass(HeroClassType classType)
	{
		if (SelectedClass == classType) return;
		SelectedClass = classType;
		SelectionChanged?.Invoke();
	}

	public void SetCharacterName(string rawName)
	{
		string trimmed = string.IsNullOrWhiteSpace(rawName) ? string.Empty : rawName.Trim();
		if (trimmed.Length == 0) return;

		if (trimmed.Length > 20)
		{
			trimmed = trimmed[..20];
		}

		CharacterName = trimmed;
		PlayerProfileState.Instance.SetDisplayName(trimmed);
		SelectionChanged?.Invoke();
	}

	public string GenerateRandomName()
	{
		string candidate = CharacterName;
		for (int i = 0; i < 6; i++)
		{
			string pick = RandomHeroNames[_rng.Next(RandomHeroNames.Length)];
			if (!string.Equals(pick, CharacterName, StringComparison.OrdinalIgnoreCase))
			{
				candidate = pick;
				break;
			}
		}

		return candidate;
	}

	public string SerializeToJson()
	{
		var dto = new HeroSelectSaveDto
		{
			SelectedClass = CurrentHero.Id,
			HeroName = CharacterName
		};

		return JsonSerializer.Serialize(dto, JsonOptions);
	}

	public bool TryLoadFromJson(string json)
	{
		if (string.IsNullOrWhiteSpace(json)) return false;

		try
		{
			HeroSelectSaveDto dto = JsonSerializer.Deserialize<HeroSelectSaveDto>(json, JsonOptions);
			if (dto == null) return false;

			if (!string.IsNullOrWhiteSpace(dto.SelectedClass) && _byId.TryGetValue(dto.SelectedClass, out HeroClassDefinition found))
			{
				SelectedClass = found.ClassType;
			}

			if (!string.IsNullOrWhiteSpace(dto.HeroName))
			{
				CharacterName = dto.HeroName.Trim();
				PlayerProfileState.Instance.SetDisplayName(CharacterName);
			}

			SelectionChanged?.Invoke();
			return true;
		}
		catch
		{
			return false;
		}
	}
}
