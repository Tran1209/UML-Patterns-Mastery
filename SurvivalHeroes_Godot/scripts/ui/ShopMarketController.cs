using System;
using System.Collections.Generic;
using Godot;
using Godot3DArena.Core;
using Godot3DArena.Services;

namespace Godot3DArena.UI;

/// <summary>
/// Controller dieu phoi man hinh Cua Hang & Cho (res://scenes/ui/ShopMarket.tscn).
/// Ke thua BaseUiScreenController + Composition voi CurrencyTopBarBinder & CloudSaveCoordinator.
/// </summary>
public partial class ShopMarketController : BaseUiScreenController
{
	[ExportCategory("Scene Navigation")]
	[Export(PropertyHint.File, "*.tscn")]
	public string LobbyScenePath { get; set; } = "res://scenes/ui/Lobby.tscn";

	private Button _btnBack;
	private Button _tabShop;
	private Button _tabAuction;
	private Button _tabChest;
	private Button _tabExchange;

	private HBoxContainer _shopTabView;
	private Button _btnOpenFeatured;
	private GridContainer _shopGrid;

	private HBoxContainer _auctionTabView;
	private OptionButton _gemSellDropdown;
	private SpinBox _priceInput;
	private Button _btnPostListing;
	private GridContainer _auctionGrid;

	private HBoxContainer _chestTabView;
	private GridContainer _exchangeTabView;

	private readonly Dictionary<ShopTabType, Button> _tabButtons = new();
	private readonly Dictionary<ShopTabType, Control> _tabViews = new();
	private readonly List<string> _sellableGemIds = new();
	private readonly Random _rng = new();

	private StyleBoxFlat _tabActiveStyle;
	private StyleBoxEmpty _tabInactiveStyle;
	private StyleBoxFlat _buyNormalStyle;
	private StyleBoxFlat _buyHoverStyle;
	private StyleBoxFlat _buyPressedStyle;
	private StyleBoxFlat _cancelNormalStyle;
	private StyleBoxFlat _cancelHoverStyle;
	private StyleBoxFlat _soldStyle;

	private static readonly Color ActiveTabFontColor = UiStyleFactory.GoldTextColor;
	private static readonly Color InactiveTabFontColor = new(0.847059f, 0.878431f, 0.933333f, 1f);

	public override void _Ready()
	{
		ResolveNodes();
		BuildCachedStyles();
		BuildToastNotification("ShopToastBanner", halfWidth: 270f, topOffset: 128f);
		InitializeSettingsOverlay(showLogoutButton: true);
		InitializeCurrencyTopBar();

		BindTopBar();
		BindTabs();
		BuildShopTabCards();
		BuildMysteryChestTab();
		BuildTokenExchangeTab();
		BindAuctionSellControls();
		RefreshAuctionListingsUi();

		AetherCircuitState.Instance.StateReloaded += RefreshSellDropdown;
		RefreshSellDropdown();

		SelectTab(ShopMarketState.Instance.InitialTab);
		ShopMarketState.Instance.InitialTab = ShopTabType.Shop;

		CallDeferred(nameof(RefreshAllButtonPivots));
	}

	protected override void OnScreenExit()
	{
		AetherCircuitState.Instance.StateReloaded -= RefreshSellDropdown;
	}

	private void ResolveNodes()
	{
		_btnBack = GetNodeOrNull<Button>("TopLeftHeader/BtnBack");
		_tabShop = GetNodeOrNull<Button>("TabBarPanel/TabRow/TabShop");
		_tabAuction = GetNodeOrNull<Button>("TabBarPanel/TabRow/TabAuction");
		_tabChest = GetNodeOrNull<Button>("TabBarPanel/TabRow/TabChest");
		_tabExchange = GetNodeOrNull<Button>("TabBarPanel/TabRow/TabExchange");

		_shopTabView = GetNodeOrNull<HBoxContainer>("ContentArea/ShopTabView");
		_btnOpenFeatured = GetNodeOrNull<Button>("ContentArea/ShopTabView/FeaturedChestCard/FeaturedVBox/BtnOpenFeatured");
		_shopGrid = GetNodeOrNull<GridContainer>("ContentArea/ShopTabView/ShopGrid");

		_auctionTabView = GetNodeOrNull<HBoxContainer>("ContentArea/AuctionTabView");
		_gemSellDropdown = GetNodeOrNull<OptionButton>("ContentArea/AuctionTabView/SellGemPanel/SellVBox/GemSellDropdown");
		_priceInput = GetNodeOrNull<SpinBox>("ContentArea/AuctionTabView/SellGemPanel/SellVBox/PriceInput");
		_btnPostListing = GetNodeOrNull<Button>("ContentArea/AuctionTabView/SellGemPanel/SellVBox/BtnPostListing");
		_auctionGrid = GetNodeOrNull<GridContainer>("ContentArea/AuctionTabView/ListingsScroll/AuctionGrid");

		_chestTabView = GetNodeOrNull<HBoxContainer>("ContentArea/ChestTabView");
		_exchangeTabView = GetNodeOrNull<GridContainer>("ContentArea/ExchangeTabView");
	}

	private void BuildCachedStyles()
	{
		_tabActiveStyle = new StyleBoxFlat
		{
			BgColor = new Color(0.184314f, 0.235294f, 0.356863f, 0.98f),
			BorderColor = new Color(0.988235f, 0.819608f, 0.364706f, 1f),
			BorderWidthBottom = 3,
			CornerRadiusTopLeft = 10, CornerRadiusTopRight = 10,
			CornerRadiusBottomLeft = 6, CornerRadiusBottomRight = 6,
			ContentMarginLeft = 10, ContentMarginRight = 10, ContentMarginTop = 6, ContentMarginBottom = 6
		};
		_tabInactiveStyle = new StyleBoxEmpty();

		_buyNormalStyle = UiStyleFactory.CreateFlatBox(new Color(0.898039f, 0.603922f, 0.156863f, 1f), new Color(0.976471f, 0.87451f, 0.545098f, 1f), 2, 8, 10, 5);
		_buyHoverStyle = UiStyleFactory.CreateFlatBox(new Color(0.956863f, 0.682353f, 0.219608f, 1f), new Color(1f, 0.945098f, 0.721569f, 1f), 2, 8, 10, 5);
		_buyPressedStyle = UiStyleFactory.CreateFlatBox(new Color(0.768627f, 0.490196f, 0.0941176f, 1f), new Color(0.952941f, 0.788235f, 0.411765f, 1f), 2, 8, 10, 5);
		_cancelNormalStyle = UiStyleFactory.CreateFlatBox(new Color(0.54f, 0.17f, 0.21f, 1f), new Color(0.96f, 0.6f, 0.6f, 1f), 2, 8, 10, 5);
		_cancelHoverStyle = UiStyleFactory.CreateFlatBox(new Color(0.66f, 0.22f, 0.26f, 1f), new Color(1f, 0.76f, 0.76f, 1f), 2, 8, 10, 5);
		_soldStyle = UiStyleFactory.CreateFlatBox(new Color(0.16f, 0.2f, 0.28f, 0.85f), new Color(0.38f, 0.44f, 0.56f, 0.7f), 2, 8, 10, 5);
	}

	private static StyleBoxFlat CreateCardStyle(ItemRarity rarity)
	{
		return UiStyleFactory.CreateFlatBox(
			new Color(0.0862745f, 0.133333f, 0.243137f, 0.95f),
			UiStyleFactory.GetRarityColor(rarity), 2, 14, marginH: 14, marginV: 12, shadowSize: 4);
	}

	private void BindTopBar()
	{
		BindActionButton(_btnBack, () => NavigateToScene(LobbyScenePath, "scene sảnh chính"), 1.08f);
		BindActionButton(_btnOpenFeatured, () => OnBuyOfferPressed(ShopMarketState.Instance.FeaturedChest), 1.03f);
	}

	private void BindTabs()
	{
		RegisterTab(ShopTabType.Shop, _tabShop, _shopTabView);
		RegisterTab(ShopTabType.AuctionMarket, _tabAuction, _auctionTabView);
		RegisterTab(ShopTabType.MysteryChest, _tabChest, _chestTabView);
		RegisterTab(ShopTabType.TokenExchange, _tabExchange, _exchangeTabView);
	}

	private void RegisterTab(ShopTabType tabType, Button button, Control view)
	{
		if (button == null || view == null) return;
		_tabButtons[tabType] = button;
		_tabViews[tabType] = view;
		button.FocusMode = FocusModeEnum.None;
		button.MouseDefaultCursorShape = CursorShape.PointingHand;
		button.Pressed += () => SelectTab(tabType);
	}

	public void SelectTab(ShopTabType tabType)
	{
		foreach (KeyValuePair<ShopTabType, Button> pair in _tabButtons)
		{
			bool active = pair.Key == tabType;
			pair.Value.AddThemeStyleboxOverride("normal", active ? _tabActiveStyle : _tabInactiveStyle);
			pair.Value.AddThemeStyleboxOverride("hover", _tabActiveStyle);
			pair.Value.AddThemeStyleboxOverride("pressed", _tabActiveStyle);
			pair.Value.AddThemeColorOverride("font_color", active ? ActiveTabFontColor : InactiveTabFontColor);
		}

		foreach (KeyValuePair<ShopTabType, Control> pair in _tabViews)
		{
			pair.Value.Visible = pair.Key == tabType;
		}

		if (tabType == ShopTabType.AuctionMarket)
		{
			RefreshSellDropdown();
			RefreshAuctionListingsUi();
		}
	}

	private void BuildShopTabCards()
	{
		if (_shopGrid == null) return;
		foreach (Node child in _shopGrid.GetChildren()) child.QueueFree();
		foreach (ShopOfferDefinition offer in ShopMarketState.Instance.ShopOffers)
			_shopGrid.AddChild(CreateOfferCard(offer, "MUA"));
	}

	private void BuildMysteryChestTab()
	{
		if (_chestTabView == null) return;
		foreach (Node child in _chestTabView.GetChildren()) child.QueueFree();
		foreach (ShopOfferDefinition chest in ShopMarketState.Instance.MysteryChests)
			_chestTabView.AddChild(CreateOfferCard(chest, "MỞ NGAY", isLargeCard: true));
	}

	private void BuildTokenExchangeTab()
	{
		if (_exchangeTabView == null) return;
		foreach (Node child in _exchangeTabView.GetChildren()) child.QueueFree();
		foreach (ShopOfferDefinition offer in ShopMarketState.Instance.TokenExchanges)
			_exchangeTabView.AddChild(CreateOfferCard(offer, "ĐỔI NGAY"));
	}

	private PanelContainer CreateOfferCard(ShopOfferDefinition offer, string actionLabel, bool isLargeCard = false)
	{
		var card = new PanelContainer
		{
			Name = $"Offer_{offer.Id}",
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ExpandFill
		};
		card.AddThemeStyleboxOverride("panel", CreateCardStyle(offer.Rarity));

		var vbox = new VBoxContainer { Alignment = BoxContainer.AlignmentMode.Center };
		vbox.AddThemeConstantOverride("separation", isLargeCard ? 16 : 8);
		card.AddChild(vbox);

		Color rarityColor = UiStyleFactory.GetRarityColor(offer.Rarity);
		var badgePanel = new PanelContainer
		{
			CustomMinimumSize = isLargeCard ? new Vector2(126f, 126f) : new Vector2(68f, 68f),
			SizeFlagsHorizontal = SizeFlags.ShrinkCenter,
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		badgePanel.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(rarityColor.Darkened(0.68f), rarityColor, 2, 14));
		vbox.AddChild(badgePanel);

		Texture2D cardIcon = LoadGemIconById(offer.GrantGemId) ?? UiIconHelper.Load(offer.IconPath);
		if (cardIcon != null)
		{
			badgePanel.AddChild(new TextureRect
			{
				Texture = cardIcon,
				ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
				StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
				MouseFilter = MouseFilterEnum.Ignore
			});
		}
		else
		{
			var badgeLabel = new Label
			{
				Text = string.IsNullOrWhiteSpace(offer.DiscountTag) ? offer.BadgeCode : $"{offer.BadgeCode}\n{offer.DiscountTag}",
				HorizontalAlignment = HorizontalAlignment.Center,
				VerticalAlignment = VerticalAlignment.Center
			};
			badgeLabel.AddThemeFontSizeOverride("font_size", isLargeCard ? 18 : 14);
			badgeLabel.AddThemeColorOverride("font_color", Colors.White);
			badgePanel.AddChild(badgeLabel);
		}

		var nameLabel = new Label { Text = offer.Name, HorizontalAlignment = HorizontalAlignment.Center };
		nameLabel.AddThemeFontSizeOverride("font_size", isLargeCard ? 19 : 15);
		nameLabel.AddThemeColorOverride("font_color", new Color(0.972549f, 0.980392f, 0.988235f, 1f));
		vbox.AddChild(nameLabel);

		if (isLargeCard)
		{
			var descLabel = new Label
			{
				Text = offer.Description,
				HorizontalAlignment = HorizontalAlignment.Center,
				AutowrapMode = TextServer.AutowrapMode.WordSmart
			};
			descLabel.AddThemeFontSizeOverride("font_size", 13);
			descLabel.AddThemeColorOverride("font_color", new Color(0.78f, 0.85f, 0.94f, 0.9f));
			vbox.AddChild(descLabel);
		}

		vbox.AddChild(CreateCurrencyPriceRow(offer.Currency, offer.Price, isLargeCard ? 20 : 16, isLargeCard ? 26 : 22, centered: true));

		Button buyBtn = CreateGoldenButton($"BtnBuy_{offer.Id}", actionLabel, isLargeCard ? 48f : 38f, isLargeCard ? 18 : 15);
		BindActionButton(buyBtn, () => OnBuyOfferPressed(offer), ButtonHoverScale);
		vbox.AddChild(buyBtn);

		return card;
	}

	private async void OnBuyOfferPressed(ShopOfferDefinition offer)
	{
		if (offer == null) return;

		if (!TryDeductCurrency(offer.Currency, offer.Price))
		{
			ShowToast($"Không đủ {ShopMarketState.GetCurrencyLabel(offer.Currency)} để mua {offer.Name}!");
			return;
		}

		string rewardSummary;
		bool aetherChanged = false;

		if (offer.IsMysteryChest)
		{
			string[] pool = offer.Id == "bronze_chest"
				? new[] { "gio_3", "hoa_4", "tg_4", "menh_4" }
				: new[] { "set_5", "hoa_5", "tg_5", "menh_5", "hoa_4" };

			string wonGemId = pool[_rng.Next(pool.Length)];
			AetherCircuitState.Instance.TryAdjustSavedGem(wonGemId, 1);
			aetherChanged = true;

			int bonusGold = offer.Id == "legendary_chest" ? 1200 : 400;
			TaloService.Instance?.TryAdjustCurrencyAndSync(CurrencyType.Gold, bonusGold);

			AetherGemDefinition gem = AetherCircuitState.Instance.FindGem(wonGemId);
			rewardSummary = $"Mở {offer.Name}: nhận +1 {gem?.Name ?? wonGemId} (vào Mạch Aether) & +{bonusGold} Vàng!";
			TaloService.Instance?.TrackEvent("chest_opened", new Dictionary<string, string> { ["chest_id"] = offer.Id, ["reward_gem"] = wonGemId });
		}
		else if (!string.IsNullOrWhiteSpace(offer.GrantGemId))
		{
			AetherCircuitState.Instance.TryAdjustSavedGem(offer.GrantGemId, offer.GrantQuantity);
			aetherChanged = true;
			AetherGemDefinition gem = AetherCircuitState.Instance.FindGem(offer.GrantGemId);
			rewardSummary = $"Đã mua {offer.Name} → +{offer.GrantQuantity} {gem?.Name} vào kho Mạch Aether!";
			TaloService.Instance?.TrackEvent("shop_purchase", new Dictionary<string, string> { ["item_id"] = offer.Id });
		}
		else if (offer.Id == "ex_gold_bag")
		{
			TaloService.Instance?.TryAdjustCurrencyAndSync(CurrencyType.Gold, offer.GrantQuantity);
			rewardSummary = $"Đổi thành công +{PlayerProfileState.FormatAmount(offer.GrantQuantity)} Vàng!";
		}
		else
		{
			InventoryState.Instance.AddItem(offer.Id, offer.GrantQuantity);
			ShopMarketState.Instance.AddOwnedItem(offer.Id, offer.GrantQuantity);
			int total = InventoryState.Instance.GetItemCount(offer.Id);
			rewardSummary = $"Đã mua {offer.Name} (túi đồ: x{total})!";
			TaloService.Instance?.TrackEvent("shop_purchase", new Dictionary<string, string> { ["item_id"] = offer.Id });
			await CloudSaveCoordinator.SaveInventoryAsync();
		}

		GD.Print($"[ShopMarket] {rewardSummary}");
		ShowToast(rewardSummary, 2.8f);

		if (aetherChanged) await CloudSaveCoordinator.SaveAetherAsync();
	}

	private void BindAuctionSellControls()
	{
		if (_gemSellDropdown != null)
		{
			_gemSellDropdown.FocusMode = FocusModeEnum.None;
			_gemSellDropdown.MouseDefaultCursorShape = CursorShape.PointingHand;
		}
		BindActionButton(_btnPostListing, OnPostAuctionListingPressed, ButtonHoverScale);
	}

	private void RefreshSellDropdown()
	{
		if (_gemSellDropdown == null || !IsInstanceValid(_gemSellDropdown)) return;

		_gemSellDropdown.Clear();
		_sellableGemIds.Clear();

		foreach (AetherGemDefinition gem in AetherCircuitState.Instance.GemCatalog)
		{
			int owned = AetherCircuitState.Instance.GetSavedGemCount(gem.Id);
			if (owned <= 0) continue;

			_sellableGemIds.Add(gem.Id);
			_gemSellDropdown.AddItem($"{gem.Name} (kho: x{owned})");
		}

		if (_sellableGemIds.Count == 0)
		{
			_gemSellDropdown.AddItem("Kho Mạch Aether đang trống");
			if (_btnPostListing != null) _btnPostListing.Disabled = true;
		}
		else if (_btnPostListing != null)
		{
			_btnPostListing.Disabled = false;
		}
	}

	private async void OnPostAuctionListingPressed()
	{
		if (_gemSellDropdown == null || _sellableGemIds.Count == 0) return;

		int selectedIdx = _gemSellDropdown.Selected;
		if (selectedIdx < 0 || selectedIdx >= _sellableGemIds.Count) return;

		string gemId = _sellableGemIds[selectedIdx];
		int priceGold = _priceInput != null ? (int)_priceInput.Value : 3500;
		AuctionListing created = ShopMarketState.Instance.CreatePlayerGemListing(gemId, priceGold, PlayerProfileState.Instance.DisplayName);
		if (created == null)
		{
			ShowToast("Không thể đăng bán ngọc (kiểm tra lại tồn kho).");
			return;
		}

		RefreshSellDropdown();
		RefreshAuctionListingsUi();
		TaloService.Instance?.TrackEvent("auction_list", new Dictionary<string, string> { ["gem_id"] = gemId, ["price_gold"] = priceGold.ToString() });

		string msg = $"Đã đăng bán {created.ItemName} lên Chợ Đấu Giá ({PlayerProfileState.FormatAmount(priceGold)} Vàng)!";
		GD.Print($"[ShopMarket] {msg}");
		ShowToast(msg, 2.6f);
		await CloudSaveCoordinator.SaveAetherAsync();
	}

	private void RefreshAuctionListingsUi()
	{
		if (_auctionGrid == null) return;
		foreach (Node child in _auctionGrid.GetChildren()) child.QueueFree();
		foreach (AuctionListing listing in ShopMarketState.Instance.AuctionListings)
			_auctionGrid.AddChild(CreateAuctionListingCard(listing));
	}

	private PanelContainer CreateAuctionListingCard(AuctionListing listing)
	{
		var card = new PanelContainer
		{
			Name = $"Auction_{listing.ListingId}",
			CustomMinimumSize = new Vector2(0f, 108f),
			SizeFlagsHorizontal = SizeFlags.ExpandFill
		};
		card.AddThemeStyleboxOverride("panel", CreateCardStyle(listing.Rarity));

		var row = new HBoxContainer();
		row.AddThemeConstantOverride("separation", 12);
		card.AddChild(row);

		Color rarityColor = UiStyleFactory.GetRarityColor(listing.Rarity);
		var badge = new PanelContainer
		{
			CustomMinimumSize = new Vector2(62f, 62f),
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		badge.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(rarityColor.Darkened(0.68f), rarityColor, 2, 12));
		row.AddChild(badge);

		Texture2D gemIcon = LoadGemIconById(listing.GrantGemId);
		if (gemIcon != null)
		{
			badge.AddChild(new TextureRect
			{
				Texture = gemIcon,
				ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
				StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
				MouseFilter = MouseFilterEnum.Ignore
			});
		}
		else
		{
			var badgeText = new Label
			{
				Text = listing.BadgeCode,
				HorizontalAlignment = HorizontalAlignment.Center,
				VerticalAlignment = VerticalAlignment.Center
			};
			badgeText.AddThemeFontSizeOverride("font_size", 13);
			badgeText.AddThemeColorOverride("font_color", Colors.White);
			badge.AddChild(badgeText);
		}

		var infoCol = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		infoCol.AddThemeConstantOverride("separation", 4);
		row.AddChild(infoCol);

		var title = new Label { Text = listing.ItemName };
		title.AddThemeFontSizeOverride("font_size", 16);
		title.AddThemeColorOverride("font_color", Colors.White);
		infoCol.AddChild(title);

		var seller = new Label { Text = $"Người bán: {listing.SellerName}" };
		seller.AddThemeFontSizeOverride("font_size", 12);
		seller.AddThemeColorOverride("font_color", new Color(0.76f, 0.83f, 0.93f, 0.9f));
		infoCol.AddChild(seller);

		infoCol.AddChild(CreateCurrencyPriceRow(listing.Currency, listing.Price, fontSize: 15, iconSize: 20, centered: false));

		var actionBtn = new Button
		{
			Name = $"BtnAuction_{listing.ListingId}",
			CustomMinimumSize = new Vector2(104f, 40f),
			SizeFlagsVertical = SizeFlags.ShrinkCenter
		};
		actionBtn.AddThemeFontSizeOverride("font_size", 13);
		actionBtn.AddThemeColorOverride("font_color", Colors.White);

		if (listing.IsSold)
		{
			actionBtn.Text = "ĐÃ BÁN";
			actionBtn.Disabled = true;
			actionBtn.AddThemeStyleboxOverride("normal", _soldStyle);
			actionBtn.AddThemeStyleboxOverride("disabled", _soldStyle);
		}
		else if (listing.IsOwnListing)
		{
			actionBtn.Text = "HUỶ BÁN";
			actionBtn.AddThemeStyleboxOverride("normal", _cancelNormalStyle);
			actionBtn.AddThemeStyleboxOverride("hover", _cancelHoverStyle);
			actionBtn.AddThemeStyleboxOverride("pressed", _cancelNormalStyle);
			BindActionButton(actionBtn, () => OnCancelOwnListingPressed(listing), ButtonHoverScale);
		}
		else
		{
			actionBtn.Text = "MUA NGAY";
			actionBtn.AddThemeStyleboxOverride("normal", _buyNormalStyle);
			actionBtn.AddThemeStyleboxOverride("hover", _buyHoverStyle);
			actionBtn.AddThemeStyleboxOverride("pressed", _buyPressedStyle);
			BindActionButton(actionBtn, () => OnBuyAuctionListingPressed(listing), ButtonHoverScale);
		}

		row.AddChild(actionBtn);
		return card;
	}

	private async void OnBuyAuctionListingPressed(AuctionListing listing)
	{
		if (listing == null || listing.IsSold) return;

		if (!TryDeductCurrency(listing.Currency, listing.Price))
		{
			ShowToast($"Không đủ {ShopMarketState.GetCurrencyLabel(listing.Currency)} để mua {listing.ItemName}!");
			return;
		}

		listing.IsSold = true;
		bool aetherChanged = false;

		if (!string.IsNullOrWhiteSpace(listing.GrantGemId))
		{
			AetherCircuitState.Instance.TryAdjustSavedGem(listing.GrantGemId, 1);
			aetherChanged = true;
		}
		else
		{
			ShopMarketState.Instance.AddOwnedItem(listing.ListingId, 1);
		}

		RefreshAuctionListingsUi();
		RefreshSellDropdown();
		TaloService.Instance?.TrackEvent("auction_buy", new Dictionary<string, string> { ["listing_id"] = listing.ListingId, ["item"] = listing.ItemName });

		string msg = $"Đã mua {listing.ItemName} từ {listing.SellerName} trên Chợ Đấu Giá!";
		GD.Print($"[ShopMarket] {msg}");
		ShowToast(msg, 2.6f);

		if (aetherChanged) await CloudSaveCoordinator.SaveAetherAsync();
	}

	private async void OnCancelOwnListingPressed(AuctionListing listing)
	{
		if (!ShopMarketState.Instance.CancelOwnListing(listing)) return;
		RefreshAuctionListingsUi();
		RefreshSellDropdown();
		ShowToast($"Đã huỷ tin bán {listing.ItemName} và hoàn trả về kho Mạch Aether.");
		await CloudSaveCoordinator.SaveAetherAsync();
	}

	private static bool TryDeductCurrency(CurrencyType type, int amount)
	{
		return TaloService.Instance != null
			? TaloService.Instance.TryAdjustCurrencyAndSync(type, -amount)
			: PlayerProfileState.Instance.AddCurrency(type, -amount);
	}

	private static Texture2D LoadGemIconById(string gemId)
	{
		AetherGemDefinition gem = AetherCircuitState.Instance.FindGem(gemId);
		return gem == null ? null : UiIconHelper.Load(gem.IconPath);
	}

	private static HBoxContainer CreateCurrencyPriceRow(CurrencyType currency, int price, int fontSize, int iconSize, bool centered)
	{
		var row = new HBoxContainer
		{
			Alignment = centered ? BoxContainer.AlignmentMode.Center : BoxContainer.AlignmentMode.Begin,
			MouseFilter = MouseFilterEnum.Ignore
		};
		row.AddThemeConstantOverride("separation", 6);

		Texture2D iconTex = UiIconHelper.Load(ShopMarketState.GetCurrencyIconPath(currency));
		if (iconTex != null)
		{
			row.AddChild(new TextureRect
			{
				CustomMinimumSize = new Vector2(iconSize, iconSize),
				SizeFlagsVertical = SizeFlags.ShrinkCenter,
				MouseFilter = MouseFilterEnum.Ignore,
				Texture = iconTex,
				ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
				StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered
			});
		}

		var lbl = new Label
		{
			Text = PlayerProfileState.FormatAmount(price),
			VerticalAlignment = VerticalAlignment.Center
		};
		lbl.AddThemeFontSizeOverride("font_size", fontSize);
		lbl.AddThemeColorOverride("font_color", GetCurrencyColor(currency));
		row.AddChild(lbl);
		return row;
	}

	private static Color GetCurrencyColor(CurrencyType type) => type switch
	{
		CurrencyType.Gold => new Color(0.992157f, 0.878431f, 0.466667f, 1f),
		CurrencyType.Diamond => new Color(0.494118f, 0.882353f, 1f, 1f),
		CurrencyType.Token => new Color(0.988235f, 0.74902f, 0.352941f, 1f),
		_ => Colors.White
	};

	private Button CreateGoldenButton(string name, string text, float minHeight, int fontSize)
	{
		var btn = new Button { Name = name, Text = text, CustomMinimumSize = new Vector2(0f, minHeight) };
		btn.AddThemeFontSizeOverride("font_size", fontSize);
		btn.AddThemeColorOverride("font_color", Colors.White);
		btn.AddThemeColorOverride("font_outline_color", new Color(0.419608f, 0.231373f, 0.0313726f, 1f));
		btn.AddThemeConstantOverride("outline_size", 3);
		btn.AddThemeStyleboxOverride("normal", _buyNormalStyle);
		btn.AddThemeStyleboxOverride("hover", _buyHoverStyle);
		btn.AddThemeStyleboxOverride("pressed", _buyPressedStyle);
		return btn;
	}

	private void RefreshAllButtonPivots()
	{
		CenterButtonPivot(_btnBack);
		CenterTopBarButtonPivots();
		CenterButtonPivot(_btnOpenFeatured);
		CenterButtonPivot(_btnPostListing);
	}
}
