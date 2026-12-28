using System;
using System.Globalization;

namespace Godot3DArena.Core;

public enum CurrencyType
{
	Gold,
	Diamond,
	Token
}

/// <summary>
/// Singleton + Observer Pattern: luu tru ho so nguoi choi va tien te dung chung giua
/// Lobby, Mach Aether, Cua Hang va lop dong bo backend (TaloService).
/// </summary>
public sealed class PlayerProfileState
{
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

	private PlayerProfileState() { }

	public void ResetLevelProgress()
	{
		if (Level == DefaultStartingLevel && Math.Abs(ExpPercent - DefaultStartingExpPercent) < 0.001f)
			return;

		Level = DefaultStartingLevel;
		ExpPercent = DefaultStartingExpPercent;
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

		ProfileChanged?.Invoke();
	}

	public void SetDisplayName(string displayName)
	{
		if (string.IsNullOrWhiteSpace(displayName)) return;
		string trimmed = displayName.Trim();
		if (string.Equals(DisplayName, trimmed, StringComparison.Ordinal)) return;
		DisplayName = trimmed;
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

		ProfileChanged?.Invoke();
		return true;
	}

	public static string FormatAmount(int amount)
	{
		return amount.ToString("N0", CultureInfo.InvariantCulture);
	}
}
