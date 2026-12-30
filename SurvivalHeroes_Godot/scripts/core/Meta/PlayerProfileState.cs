using System;
using System.Globalization;
using System.Text.Json;

namespace Godot3DArena.Core;

public enum CurrencyType
{
	Gold,
	Diamond,
	Token
}

public readonly record struct MatchRewardSummary(int Gold, int Tokens, float ExpPercent, int LevelsGained);

internal sealed class PlayerProfileLocalDto
{
	public string Identifier { get; set; } = "trung_kien_01";
	public string DisplayName { get; set; } = "Trung Kiên";
	public int Level { get; set; } = 1;
	public float ExpPercent { get; set; }
	public int Gold { get; set; } = 25400;
	public int Diamonds { get; set; } = 480;
	public int Tokens { get; set; } = 120;
}

/// <summary>
/// Singleton + Observer Pattern: luu tru ho so nguoi choi va tien te dung chung giua
/// Lobby, Mach Aether, Cua Hang va lop dong bo backend (TaloService).
/// </summary>
public sealed class PlayerProfileState
{
	public const string LocalSavePath = "user://player_profile_local.json";
	public const int DefaultStartingLevel = 1;
	public const float DefaultStartingExpPercent = 0f;

	public static PlayerProfileState Instance { get; } = new();

	public event Action ProfileChanged;

	public string Identifier { get; private set; } = "trung_kien_01";
	public string DisplayName { get; private set; } = "Trung Kiên";
	public int Level { get; private set; } = DefaultStartingLevel;
	public float ExpPercent { get; private set; } = DefaultStartingExpPercent;
	public int Gold { get; private set; } = 25400;
	public int Diamonds { get; private set; } = 480;
	public int Tokens { get; private set; } = 120;
	public bool IsOnlineSynced { get; private set; }
	public string SyncStatusText { get; private set; } = "Offline (Chưa gắn Talo Key)";

	private PlayerProfileState()
	{
		LoadLocalIfPresent();
	}

	public void ResetLevelProgress()
	{
		if (Level == DefaultStartingLevel && Math.Abs(ExpPercent - DefaultStartingExpPercent) < 0.001f)
			return;

		Level = DefaultStartingLevel;
		ExpPercent = DefaultStartingExpPercent;
		SaveLocal();
		ProfileChanged?.Invoke();
	}

	public void ApplyProfile(
		string identifier,
		string displayName,
		int level,
		float expPercent,
		int gold,
		int diamonds,
		int tokens,
		bool isOnlineSynced,
		string syncStatusText)
	{
		if (!string.IsNullOrWhiteSpace(identifier)) Identifier = identifier;
		if (!string.IsNullOrWhiteSpace(displayName)) DisplayName = displayName;
		Level = Math.Max(1, level);
		ExpPercent = Math.Clamp(expPercent, 0f, 100f);
		Gold = Math.Max(0, gold);
		Diamonds = Math.Max(0, diamonds);
		Tokens = Math.Max(0, tokens);
		IsOnlineSynced = isOnlineSynced;
		SyncStatusText = syncStatusText ?? string.Empty;

		SaveLocal();
		ProfileChanged?.Invoke();
	}

	public void SetDisplayName(string displayName)
	{
		if (string.IsNullOrWhiteSpace(displayName)) return;
		string trimmed = displayName.Trim();
		if (string.Equals(DisplayName, trimmed, StringComparison.Ordinal)) return;
		DisplayName = trimmed;
		SaveLocal();
		ProfileChanged?.Invoke();
	}

	public void SetSyncStatus(bool isOnlineSynced, string statusText)
	{
		IsOnlineSynced = isOnlineSynced;
		SyncStatusText = statusText ?? string.Empty;
		ProfileChanged?.Invoke();
	}

	public bool AddCurrency(CurrencyType type, int delta)
	{
		switch (type)
		{
			case CurrencyType.Gold:
				if (Gold + delta < 0) return false;
				Gold += delta;
				break;
			case CurrencyType.Diamond:
				if (Diamonds + delta < 0) return false;
				Diamonds += delta;
				break;
			case CurrencyType.Token:
				if (Tokens + delta < 0) return false;
				Tokens += delta;
				break;
			default:
				return false;
		}

		SaveLocal();
		ProfileChanged?.Invoke();
		return true;
	}

	public MatchRewardSummary GrantMatchRewards(int goldGain, int tokenGain, float expPercentGain)
	{
		int safeGold = Math.Max(0, goldGain);
		int safeTokens = Math.Max(0, tokenGain);
		float safeExp = MathF.Max(0f, expPercentGain);

		Gold += safeGold;
		Tokens += safeTokens;
		ExpPercent += safeExp;

		int levelsGained = 0;
		while (ExpPercent >= 100f)
		{
			ExpPercent -= 100f;
			Level++;
			levelsGained++;
		}

		SaveLocal();
		ProfileChanged?.Invoke();
		return new MatchRewardSummary(safeGold, safeTokens, safeExp, levelsGained);
	}

	private void SaveLocal()
	{
		try
		{
			var dto = new PlayerProfileLocalDto
			{
				Identifier = Identifier,
				DisplayName = DisplayName,
				Level = Level,
				ExpPercent = ExpPercent,
				Gold = Gold,
				Diamonds = Diamonds,
				Tokens = Tokens
			};
			LocalJsonStorage.SaveText(LocalSavePath, JsonSerializer.Serialize(dto));
		}
		catch
		{
			// Khong chan gameplay neu khong ghi duoc file cuc bo
		}
	}

	private void LoadLocalIfPresent()
	{
		if (!LocalJsonStorage.TryReadText(LocalSavePath, out string json) || string.IsNullOrWhiteSpace(json))
			return;
		try
		{
			var dto = JsonSerializer.Deserialize<PlayerProfileLocalDto>(json);
			if (dto == null) return;
			if (!string.IsNullOrWhiteSpace(dto.Identifier)) Identifier = dto.Identifier;
			if (!string.IsNullOrWhiteSpace(dto.DisplayName)) DisplayName = dto.DisplayName;
			Level = Math.Max(1, dto.Level);
			ExpPercent = Math.Clamp(dto.ExpPercent, 0f, 99.9f);
			Gold = Math.Max(0, dto.Gold);
			Diamonds = Math.Max(0, dto.Diamonds);
			Tokens = Math.Max(0, dto.Tokens);
		}
		catch
		{
			// Bo qua file loi dinh dang
		}
	}

	public static string FormatAmount(int amount)
	{
		return amount.ToString("N0", CultureInfo.InvariantCulture);
	}
}
