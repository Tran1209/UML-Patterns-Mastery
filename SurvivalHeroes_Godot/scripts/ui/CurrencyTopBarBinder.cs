using System;
using System.Collections.Generic;
using Godot;
using Godot3DArena.Core;
using Godot3DArena.Services;

namespace Godot3DArena.UI;

/// <summary>
/// Composition Component: dong bo thanh tien te (Gold / Diamond / Token + nut nap thu),
/// nut Hop Thu va nut Cai Dat dung chung cho Lobby, Mach Aether, Cua Hang va Tui Do.
/// </summary>
public sealed class CurrencyTopBarBinder : IDisposable
{
	private readonly Label _goldValueLabel;
	private readonly Label _diamondValueLabel;
	private readonly Label _tokenValueLabel;
	private readonly Button _btnAddGold;
	private readonly Button _btnAddDiamond;
	private readonly Button _btnAddToken;
	private readonly Button _btnMail;
	private readonly Button _btnSettings;
	private readonly Action<string> _notify;
	private bool _disposed;

	public CurrencyTopBarBinder(
		BaseUiScreenController owner,
		Action onMailPressed,
		Action onSettingsPressed,
		Action<string> notify)
	{
		_notify = notify;

		_goldValueLabel = owner.GetNodeOrNull<Label>("TopRightBar/GoldPill/Row/Value");
		_diamondValueLabel = owner.GetNodeOrNull<Label>("TopRightBar/DiamondPill/Row/Value");
		_tokenValueLabel = owner.GetNodeOrNull<Label>("TopRightBar/TokenPill/Row/Value");

		_btnAddGold = owner.GetNodeOrNull<Button>("TopRightBar/GoldPill/Row/AddBtn");
		_btnAddDiamond = owner.GetNodeOrNull<Button>("TopRightBar/DiamondPill/Row/AddBtn");
		_btnAddToken = owner.GetNodeOrNull<Button>("TopRightBar/TokenPill/Row/AddBtn");
		_btnMail = owner.GetNodeOrNull<Button>("TopRightBar/MailButton");
		_btnSettings = owner.GetNodeOrNull<Button>("TopRightBar/SettingsButton");

		owner.BindActionButton(_btnAddGold, () => OnTopUpPressed(CurrencyType.Gold, "Vàng", 500), 1.08f);
		owner.BindActionButton(_btnAddDiamond, () => OnTopUpPressed(CurrencyType.Diamond, "Kim cương", 50), 1.08f);
		owner.BindActionButton(_btnAddToken, () => OnTopUpPressed(CurrencyType.Token, "Huy hiệu", 10), 1.08f);
		owner.BindActionButton(_btnMail, onMailPressed ?? (() => _notify?.Invoke("[Hộp Thư] Giao diện đang được tích hợp...")), 1.06f);
		owner.BindActionButton(_btnSettings, onSettingsPressed ?? owner.ToggleSettingsOverlay, 1.06f);

		PlayerProfileState.Instance.ProfileChanged += RefreshCurrency;
		RefreshCurrency();
	}

	public IEnumerable<Button> GetManagedButtons()
	{
		if (_btnAddGold != null) yield return _btnAddGold;
		if (_btnAddDiamond != null) yield return _btnAddDiamond;
		if (_btnAddToken != null) yield return _btnAddToken;
		if (_btnMail != null) yield return _btnMail;
		if (_btnSettings != null) yield return _btnSettings;
	}

	public void RefreshCurrency()
	{
		if (_disposed) return;

		PlayerProfileState profile = PlayerProfileState.Instance;
		if (GodotObject.IsInstanceValid(_goldValueLabel))
		{
			_goldValueLabel.Text = PlayerProfileState.FormatAmount(profile.Gold);
		}
		if (GodotObject.IsInstanceValid(_diamondValueLabel))
		{
			_diamondValueLabel.Text = PlayerProfileState.FormatAmount(profile.Diamonds);
		}
		if (GodotObject.IsInstanceValid(_tokenValueLabel))
		{
			_tokenValueLabel.Text = PlayerProfileState.FormatAmount(profile.Tokens);
		}
	}

	private void OnTopUpPressed(CurrencyType type, string currencyName, int amount)
	{
		if (TaloService.Instance != null)
		{
			TaloService.Instance.TryAdjustCurrencyAndSync(type, amount);
			string syncLabel = TaloService.Instance.IsIdentified ? "đã đồng bộ Talo" : "lưu cục bộ (Offline)";
			_notify?.Invoke($"+{amount} {currencyName} ({syncLabel})");
		}
		else
		{
			PlayerProfileState.Instance.AddCurrency(type, amount);
			_notify?.Invoke($"+{amount} {currencyName}");
		}
	}

	public void Dispose()
	{
		if (_disposed) return;
		_disposed = true;
		PlayerProfileState.Instance.ProfileChanged -= RefreshCurrency;
	}
}
