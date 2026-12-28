using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Godot3DArena.Core;
using Godot3DArena.Services;

namespace Godot3DArena.UI;

/// <summary>
/// Controller dieu phoi man hinh Tui Do & Dai Tiep Te (res://scenes/ui/Inventory.tscn).
/// Ke thua BaseUiScreenController + Composition voi CurrencyTopBarBinder & CloudSaveCoordinator.
/// </summary>
public partial class InventoryController : BaseUiScreenController
{
	[ExportCategory("Scene Navigation")]
	[Export(PropertyHint.File, "*.tscn")]
	public string LobbyScenePath { get; set; } = "res://scenes/ui/Lobby.tscn";

	[Export(PropertyHint.File, "*.tscn")]
	public string AetherCircuitScenePath { get; set; } = "res://scenes/ui/AetherCircuit.tscn";

	private sealed record GridEntry(
		string Key,
		string Name,
		string BadgeCode,
		InventoryCategory Category,
		ItemRarity Rarity,
		int Count,
		string Description,
		string MetaText,
		int SellGold,
		bool IsAetherGem,
		bool IsOpenable,
		int PreferredBeltSlot,
		int EquippedBeltSlot,
		string IconPath = null);

	private Button _btnBack;
	private readonly Button[] _beltButtons = new Button[InventoryState.BeltSlotCount];
	private Button _tabAll;
	private Button _tabPotion;
	private Button _tabTactical;
	private Button _tabAetherGem;
	private Button _tabChest;
	private GridContainer _inventoryGrid;

	private PanelContainer _detailIconBox;
	private TextureRect _detailIconTexture;
	private Label _detailIconLabel;
	private Label _detailTitleLabel;
	private Label _detailSubLabel;
	private Label _detailDescLabel;
	private Label _detailMetaLabel;
	private Label _detailNoteLabel;
	private Button _btnSell;
	private Button _btnPrimaryAction;

	private readonly Dictionary<InventoryCategory, Button> _filterTabs = new();
	private readonly Random _rng = new();

	private InventoryCategory _activeCategory = InventoryCategory.All;
	private string _selectedEntryKey = "speed_charm";
	private int _selectedBeltSlot = 1;
	private GridEntry _selectedEntry;

	private StyleBoxFlat _tabActiveStyle;
	private StyleBoxFlat _tabInactiveStyle;

	private static readonly Color ActiveTabFontColor = new(0.0941176f, 0.0705882f, 0.0313726f, 1f);
	private static readonly Color InactiveTabFontColor = new(0.909804f, 0.933333f, 0.980392f, 1f);

	public override void _Ready()
	{
		ResolveNodes();
		BuildCachedStyles();
		BuildToastNotification("InventoryToastBanner", halfWidth: 270f, topOffset: 74f);
		InitializeSettingsOverlay(showLogoutButton: true);
		InitializeCurrencyTopBar();

		CloudSaveCoordinator.LoadInventoryLocalIfPresent();

		BindActionButton(_btnBack, () => NavigateToScene(LobbyScenePath, "scene sảnh chính"), 1.08f);
		BindBeltButtons();
		BindFilterTabs();
		BindActionButton(_btnSell, OnSellPressed, ButtonHoverScale);
		BindActionButton(_btnPrimaryAction, OnPrimaryActionPressed, ButtonHoverScale);

		InventoryState.Instance.InventoryChanged += RefreshAllViews;
		AetherCircuitState.Instance.StateReloaded += RefreshAllViews;

		SelectCategory(InventoryCategory.All);
		SyncInventoryFromTaloAsync();
		CallDeferred(nameof(RefreshAllButtonPivots));
	}

	protected override void OnScreenExit()
	{
		InventoryState.Instance.InventoryChanged -= RefreshAllViews;
		AetherCircuitState.Instance.StateReloaded -= RefreshAllViews;
	}

	private void ResolveNodes()
	{
		_btnBack = GetNodeOrNull<Button>("TopLeftHeader/BtnBack");

		const string beltRow = "MainSplit/LeftHeroPanel/LeftVBox/SupplyBeltBox/BeltVBox/BeltSlotsRow";
		for (int i = 0; i < InventoryState.BeltSlotCount; i++)
		{
			_beltButtons[i] = GetNodeOrNull<Button>($"{beltRow}/BeltBtn{i}");
		}

		const string gridPanel = "MainSplit/RightColumnVBox/RightGridPanel/GridVBox";
		_tabAll = GetNodeOrNull<Button>($"{gridPanel}/FilterTabRow/TabAll");
		_tabPotion = GetNodeOrNull<Button>($"{gridPanel}/FilterTabRow/TabPotion");
		_tabTactical = GetNodeOrNull<Button>($"{gridPanel}/FilterTabRow/TabTactical");
		_tabAetherGem = GetNodeOrNull<Button>($"{gridPanel}/FilterTabRow/TabAetherGem");
		_tabChest = GetNodeOrNull<Button>($"{gridPanel}/FilterTabRow/TabChest");
		_inventoryGrid = GetNodeOrNull<GridContainer>($"{gridPanel}/GridScroll/InventoryGrid");

		const string detailRow = "MainSplit/RightColumnVBox/DetailPanel/DetailRow";
		_detailIconBox = GetNodeOrNull<PanelContainer>($"{detailRow}/DetailIconBox");
		_detailIconTexture = GetNodeOrNull<TextureRect>($"{detailRow}/DetailIconBox/DetailIconTexture");
		_detailIconLabel = GetNodeOrNull<Label>($"{detailRow}/DetailIconBox/DetailIconLabel");
		_detailTitleLabel = GetNodeOrNull<Label>($"{detailRow}/DetailInfoVBox/DetailTitleLabel");
		_detailSubLabel = GetNodeOrNull<Label>($"{detailRow}/DetailInfoVBox/DetailSubLabel");
		_detailDescLabel = GetNodeOrNull<Label>($"{detailRow}/DetailInfoVBox/DetailDescLabel");
		_detailMetaLabel = GetNodeOrNull<Label>($"{detailRow}/DetailInfoVBox/DetailMetaLabel");
		_detailNoteLabel = GetNodeOrNull<Label>($"{detailRow}/DetailInfoVBox/DetailNoteLabel");
		_btnSell = GetNodeOrNull<Button>($"{detailRow}/DetailActionsVBox/BtnSell");
		_btnPrimaryAction = GetNodeOrNull<Button>($"{detailRow}/DetailActionsVBox/BtnPrimaryAction");
	}

	private void BuildCachedStyles()
	{
		_tabActiveStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.921569f, 0.654902f, 0.184314f, 1f),
			new Color(1f, 0.92549f, 0.666667f, 1f), 2, 9, marginH: 8, marginV: 6);

		_tabInactiveStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.0941176f, 0.14902f, 0.258824f, 0.92f),
			new Color(0.490196f, 0.568627f, 0.705882f, 0.75f), 1, 9, marginH: 8, marginV: 6);
	}

	private void BindBeltButtons()
	{
		for (int i = 0; i < _beltButtons.Length; i++)
		{
			int slotIndex = i;
			BindActionButton(_beltButtons[i], () => OnBeltSlotClicked(slotIndex), 1.03f);
		}
	}

	private void BindFilterTabs()
	{
		RegisterFilterTab(InventoryCategory.All, _tabAll);
		RegisterFilterTab(InventoryCategory.Potion, _tabPotion);
		RegisterFilterTab(InventoryCategory.Tactical, _tabTactical);
		RegisterFilterTab(InventoryCategory.AetherGem, _tabAetherGem);
		RegisterFilterTab(InventoryCategory.Chest, _tabChest);
	}

	private void RegisterFilterTab(InventoryCategory category, Button button)
	{
		if (button == null) return;
		_filterTabs[category] = button;
		BindActionButton(button, () => SelectCategory(category), ButtonHoverScale);
	}

	public void SelectCategory(InventoryCategory category)
	{
		_activeCategory = category;
		foreach (KeyValuePair<InventoryCategory, Button> pair in _filterTabs)
		{
			bool active = pair.Key == category;
			pair.Value.AddThemeStyleboxOverride("normal", active ? _tabActiveStyle : _tabInactiveStyle);
			pair.Value.AddThemeStyleboxOverride("hover", _tabActiveStyle);
			pair.Value.AddThemeStyleboxOverride("pressed", _tabActiveStyle);
			pair.Value.AddThemeColorOverride("font_color", active ? ActiveTabFontColor : InactiveTabFontColor);
		}

		RefreshAllViews();
	}

	private void RefreshAllViews()
	{
		if (!IsInstanceValid(this)) return;
		RefreshSupplyBeltUi();
		List<GridEntry> entries = BuildVisibleEntries();
		RebuildInventoryGrid(entries);
		RefreshDetailPanel(entries);
	}

	private void RefreshSupplyBeltUi()
	{
		for (int i = 0; i < _beltButtons.Length; i++)
		{
			Button btn = _beltButtons[i];
			if (btn == null) continue;

			InventoryItemDefinition def = InventoryState.Instance.FindItem(InventoryState.Instance.GetBeltSlotItemId(i));
			bool isSelectedSlot = i == _selectedBeltSlot;

			Color borderCol = isSelectedSlot
				? new Color(1f, 0.89f, 0.42f, 1f)
				: (def != null ? UiStyleFactory.GetRarityColor(def.Rarity) : new Color(0.45f, 0.52f, 0.66f, 0.65f));

			Color bgCol = isSelectedSlot
				? new Color(0.14f, 0.21f, 0.36f, 0.98f)
				: new Color(0.086f, 0.137f, 0.239f, 0.94f);

			StyleBoxFlat style = UiStyleFactory.CreateFlatBox(bgCol, borderCol, isSelectedSlot ? 3 : 2, 10, 6, 6);
			btn.AddThemeStyleboxOverride("normal", style);
			btn.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(bgCol.Lightened(0.08f), new Color(1f, 0.9f, 0.48f, 1f), 3, 10, 6, 6));
			btn.AddThemeStyleboxOverride("pressed", style);

			string hotkey = InventoryState.BeltHotkeys[i];
			if (def == null)
			{
				btn.Icon = null;
				btn.Text = $"{hotkey} Ô TRỐNG\nBấm vật phẩm để gắn";
				btn.AddThemeColorOverride("font_color", new Color(0.72f, 0.78f, 0.88f, 0.75f));
			}
			else
			{
				UiIconHelper.ApplyLeadingIcon(btn, def.IconPath, maxIconWidth: 36, separation: 8);
				int count = InventoryState.Instance.GetItemCount(def.Id);
				int carried = Math.Min(count, Math.Max(1, def.MaxPerMatch));
				btn.Text = $"{hotkey} {def.Name}\n{carried}/{def.MaxPerMatch} • Kho: x{count}";
				btn.AddThemeColorOverride("font_color", isSelectedSlot ? new Color(0.992f, 0.89f, 0.52f, 1f) : Colors.White);
			}
		}
	}

	private List<GridEntry> BuildVisibleEntries()
	{
		var entries = new List<GridEntry>();

		foreach (InventoryItemDefinition item in InventoryState.Instance.ItemCatalog)
		{
			int count = InventoryState.Instance.GetItemCount(item.Id);
			if (count <= 0) continue;
			if (_activeCategory != InventoryCategory.All && _activeCategory != item.Category) continue;

			entries.Add(new GridEntry(
				item.Id, item.Name, item.BadgeCode, item.Category, item.Rarity, count,
				item.Description, item.StatsNote, item.SellPriceGold,
				IsAetherGem: false, IsOpenable: item.IsOpenable,
				PreferredBeltSlot: item.PreferredBeltSlot,
				EquippedBeltSlot: InventoryState.Instance.FindEquippedBeltSlot(item.Id),
				IconPath: item.IconPath));
		}

		if (_activeCategory == InventoryCategory.All || _activeCategory == InventoryCategory.AetherGem)
		{
			foreach (AetherGemDefinition gem in AetherCircuitState.Instance.GemCatalog)
			{
				int count = AetherCircuitState.Instance.GetSavedGemCount(gem.Id);
				if (count <= 0) continue;

				ItemRarity rarity = gem.PowerLevel >= 5
					? ItemRarity.Legendary
					: (gem.PowerLevel >= 4 ? ItemRarity.Epic : ItemRarity.Uncommon);

				entries.Add(new GridEntry(
					$"gem:{gem.Id}", gem.Name, gem.ShortLabel.Replace("\n", " "),
					InventoryCategory.AetherGem, rarity, count,
					$"{gem.EffectSummary} (dùng để lắp vào vòng Mạch Aether)",
					$"Cấp sức mạnh Mạch: +{gem.PowerLevel}  |  Bậc {gem.TierRoman}",
					SellGold: gem.PowerLevel * 180,
					IsAetherGem: true, IsOpenable: false,
					PreferredBeltSlot: -1, EquippedBeltSlot: -1,
					IconPath: gem.IconPath));
			}
		}

		return entries;
	}

	private void RebuildInventoryGrid(List<GridEntry> entries)
	{
		if (_inventoryGrid == null) return;
		foreach (Node child in _inventoryGrid.GetChildren()) child.QueueFree();

		if (!entries.Exists(e => string.Equals(e.Key, _selectedEntryKey, StringComparison.OrdinalIgnoreCase)))
		{
			_selectedEntryKey = entries.Count > 0 ? entries[0].Key : string.Empty;
		}

		foreach (GridEntry entry in entries)
		{
			_inventoryGrid.AddChild(CreateGridSlotButton(entry));
		}

		for (int i = entries.Count; i < 15; i++)
		{
			var emptyBox = new PanelContainer { CustomMinimumSize = new Vector2(0f, 88f), SizeFlagsHorizontal = SizeFlags.ExpandFill };
			emptyBox.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(
				new Color(0.0588235f, 0.0941176f, 0.172549f, 0.58f), new Color(0.32f, 0.4f, 0.56f, 0.4f), 1, 10, 6, 6));
			_inventoryGrid.AddChild(emptyBox);
		}
	}

	private Button CreateGridSlotButton(GridEntry entry)
	{
		bool isSelected = string.Equals(entry.Key, _selectedEntryKey, StringComparison.OrdinalIgnoreCase);
		Color rarityColor = UiStyleFactory.GetRarityColor(entry.Rarity);
		Color border = isSelected ? new Color(1f, 0.9f, 0.42f, 1f) : rarityColor;
		Color bg = isSelected ? rarityColor.Darkened(0.58f) : new Color(0.0862745f, 0.137255f, 0.243137f, 0.96f);

		var btn = new Button
		{
			Name = $"InvSlot_{entry.Key.Replace(":", "_")}",
			CustomMinimumSize = new Vector2(0f, 88f),
			SizeFlagsHorizontal = SizeFlags.ExpandFill
		};

		StyleBoxFlat normalStyle = UiStyleFactory.CreateFlatBox(bg, border, isSelected ? 3 : 2, 10, 6, 6);
		StyleBoxFlat hoverStyle = UiStyleFactory.CreateFlatBox(bg.Lightened(0.12f), new Color(1f, 0.92f, 0.52f, 1f), 3, 10, 6, 6);
		btn.AddThemeStyleboxOverride("normal", normalStyle);
		btn.AddThemeStyleboxOverride("hover", hoverStyle);
		btn.AddThemeStyleboxOverride("pressed", normalStyle);

		Texture2D itemIcon = UiIconHelper.Load(entry.IconPath);
		if (itemIcon != null)
		{
			btn.Text = string.Empty;
			var vbox = new VBoxContainer
			{
				AnchorRight = 1f, AnchorBottom = 1f,
				OffsetLeft = 4f, OffsetTop = 4f, OffsetRight = -4f, OffsetBottom = -4f,
				MouseFilter = MouseFilterEnum.Ignore
			};
			vbox.AddThemeConstantOverride("separation", 2);
			btn.AddChild(vbox);

			vbox.AddChild(new TextureRect
			{
				Texture = itemIcon,
				SizeFlagsVertical = SizeFlags.ExpandFill,
				ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
				StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
				MouseFilter = MouseFilterEnum.Ignore
			});

			var cntLabel = new Label { Text = $"x{entry.Count}", HorizontalAlignment = HorizontalAlignment.Right, MouseFilter = MouseFilterEnum.Ignore };
			cntLabel.AddThemeFontSizeOverride("font_size", 11);
			cntLabel.AddThemeColorOverride("font_color", Colors.White);
			vbox.AddChild(cntLabel);
		}
		else
		{
			string hkPrefix = entry.EquippedBeltSlot >= 0 ? $"{InventoryState.BeltHotkeys[entry.EquippedBeltSlot]} " : string.Empty;
			btn.Text = $"{hkPrefix}{entry.BadgeCode}\nx{entry.Count}";
			btn.AddThemeFontSizeOverride("font_size", 13);
			btn.AddThemeColorOverride("font_color", Colors.White);
		}

		BindActionButton(btn, () =>
		{
			_selectedEntryKey = entry.Key;
			if (entry.EquippedBeltSlot >= 0) _selectedBeltSlot = entry.EquippedBeltSlot;
			else if (entry.PreferredBeltSlot >= 0) _selectedBeltSlot = entry.PreferredBeltSlot;
			RefreshAllViews();
		}, 1.04f);

		return btn;
	}

	private void RefreshDetailPanel(List<GridEntry> entries)
	{
		_selectedEntry = entries.Find(e => string.Equals(e.Key, _selectedEntryKey, StringComparison.OrdinalIgnoreCase));

		if (_selectedEntry == null)
		{
			if (_detailIconTexture != null) _detailIconTexture.Visible = false;
			if (_detailIconLabel != null)
			{
				_detailIconLabel.Visible = true;
				_detailIconLabel.Text = "TRỐNG";
			}
			if (_detailTitleLabel != null) _detailTitleLabel.Text = "KHÔNG CÓ VẬT PHẨM";
			if (_detailSubLabel != null) _detailSubLabel.Text = "(Chọn tab khác hoặc mua thêm ở Cửa Hàng)";
			if (_detailDescLabel != null) _detailDescLabel.Text = "Kho ở danh mục này hiện đang trống.";
			if (_detailMetaLabel != null) _detailMetaLabel.Text = string.Empty;
			if (_detailNoteLabel != null) _detailNoteLabel.Text = string.Empty;
			if (_btnSell != null) _btnSell.Disabled = true;
			if (_btnPrimaryAction != null) _btnPrimaryAction.Disabled = true;
			return;
		}

		Color rarityColor = UiStyleFactory.GetRarityColor(_selectedEntry.Rarity);
		if (_detailIconBox != null)
		{
			_detailIconBox.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(rarityColor.Darkened(0.68f), rarityColor, 2, 12, 6, 6));
			Texture2D detailTex = UiIconHelper.Load(_selectedEntry.IconPath);
			bool hasIcon = detailTex != null && _detailIconTexture != null;

			if (_detailIconTexture != null)
			{
				_detailIconTexture.Texture = detailTex;
				_detailIconTexture.Visible = hasIcon;
			}
			if (_detailIconLabel != null) _detailIconLabel.Visible = !hasIcon;
		}

		string hkTag = _selectedEntry.EquippedBeltSlot >= 0 ? $"{InventoryState.BeltHotkeys[_selectedEntry.EquippedBeltSlot]}\n" : string.Empty;
		if (_detailIconLabel != null) _detailIconLabel.Text = $"{hkTag}{_selectedEntry.BadgeCode}\nx{_selectedEntry.Count}";

		if (_detailTitleLabel != null)
		{
			_detailTitleLabel.Text = _selectedEntry.Name.ToUpperInvariant();
			_detailTitleLabel.AddThemeColorOverride("font_color", rarityColor.Lightened(0.2f));
		}

		if (_detailSubLabel != null)
		{
			string slotNote = _selectedEntry.EquippedBeltSlot >= 0
				? $" • Đang gắn Ô {InventoryState.BeltHotkeys[_selectedEntry.EquippedBeltSlot]}"
				: (_selectedEntry.PreferredBeltSlot >= 0 ? $" • Gợi ý Ô {InventoryState.BeltHotkeys[_selectedEntry.PreferredBeltSlot]}" : string.Empty);
			_detailSubLabel.Text = $"({GetCategoryName(_selectedEntry.Category)}{slotNote})";
		}

		if (_detailDescLabel != null) _detailDescLabel.Text = _selectedEntry.Description;
		if (_detailMetaLabel != null) _detailMetaLabel.Text = _selectedEntry.MetaText;
		if (_detailNoteLabel != null)
		{
			_detailNoteLabel.Text = _selectedEntry.PreferredBeltSlot >= 0
				? "Chỉ tiêu hao khi đã bấm dùng trong trận"
				: (_selectedEntry.IsOpenable ? "Mở nhận vật phẩm & đồng bộ lên Talo Cloud" : "Đồng bộ kho giữa Cửa Hàng & Mạch Aether");
		}

		if (_btnSell != null)
		{
			_btnSell.Disabled = false;
			_btnSell.Text = $"BÁN (+{PlayerProfileState.FormatAmount(_selectedEntry.SellGold)} Vàng)";
		}

		if (_btnPrimaryAction != null)
		{
			_btnPrimaryAction.Disabled = false;
			if (_selectedEntry.IsAetherGem) _btnPrimaryAction.Text = "MỞ MẠCH AETHER";
			else if (_selectedEntry.IsOpenable) _btnPrimaryAction.Text = "MỞ NGAY";
			else if (_selectedEntry.PreferredBeltSlot >= 0)
				_btnPrimaryAction.Text = _selectedEntry.EquippedBeltSlot >= 0 ? "THÁO KHỎI ĐAI" : $"GẮN VÀO ĐAI {InventoryState.BeltHotkeys[_selectedBeltSlot]}";
			else
			{
				_btnPrimaryAction.Text = "VẬT PHẨM SƯU TẦM";
				_btnPrimaryAction.Disabled = true;
			}
		}
	}

	private static string GetCategoryName(InventoryCategory cat) => cat switch
	{
		InventoryCategory.Potion => "Thuốc hồi phục",
		InventoryCategory.Tactical => "Vật phẩm chiến thuật",
		InventoryCategory.AetherGem => "Ngọc Mạch Aether",
		InventoryCategory.Chest => "Rương & Gói quà",
		_ => "Vật phẩm"
	};

	private void OnBeltSlotClicked(int slotIndex)
	{
		_selectedBeltSlot = slotIndex;
		string equippedId = InventoryState.Instance.GetBeltSlotItemId(slotIndex);
		if (!string.IsNullOrEmpty(equippedId)) _selectedEntryKey = equippedId;

		RefreshAllViews();
		ShowToast($"Đang chọn ô Đai Tiếp Tế {InventoryState.BeltHotkeys[slotIndex]}");
	}

	private async void OnPrimaryActionPressed()
	{
		if (_selectedEntry == null) return;

		if (_selectedEntry.IsAetherGem)
		{
			NavigateToScene(AetherCircuitScenePath, "Mạch Aether");
			return;
		}

		if (_selectedEntry.IsOpenable)
		{
			await OpenChestOrPouchAsync(_selectedEntry.Key);
			return;
		}

		if (_selectedEntry.PreferredBeltSlot >= 0)
		{
			bool changed = _selectedEntry.EquippedBeltSlot >= 0
				? InventoryState.Instance.TryUnequipBeltSlot(_selectedEntry.EquippedBeltSlot, out string msg)
				: InventoryState.Instance.TryEquipToBelt(_selectedEntry.Key, _selectedBeltSlot, out msg);

			ShowToast(msg);
			if (changed)
			{
				GD.Print($"[Inventory] {msg}");
				await CloudSaveCoordinator.SaveInventoryAsync();
			}
		}
	}

	private async Task OpenChestOrPouchAsync(string itemId)
	{
		if (!InventoryState.Instance.TryConsumeItem(itemId, 1))
		{
			ShowToast("Đã hết rương / gói quà này trong túi.");
			return;
		}

		bool aetherChanged = false;
		string msg;

		if (itemId == "gold_pouch")
		{
			TaloService.Instance?.TryAdjustCurrencyAndSync(CurrencyType.Gold, 1500);
			msg = "Mở Túi Vàng Cổ: nhận ngay +1,500 Vàng!";
		}
		else if (itemId == "crystal_pack")
		{
			string[] pool = { "set_5", "hoa_4", "tg_4", "menh_4", "gio_3" };
			string gemId = pool[_rng.Next(pool.Length)];
			AetherCircuitState.Instance.TryAdjustSavedGem(gemId, 1);
			aetherChanged = true;
			msg = $"Mở Gói Tinh Thạch: nhận +1 {AetherCircuitState.Instance.FindGem(gemId)?.Name ?? gemId}!";
		}
		else
		{
			string[] pool = { "set_5", "hoa_5", "tg_5", "menh_5", "hoa_4" };
			string gemId = pool[_rng.Next(pool.Length)];
			AetherCircuitState.Instance.TryAdjustSavedGem(gemId, 1);
			aetherChanged = true;
			TaloService.Instance?.TryAdjustCurrencyAndSync(CurrencyType.Gold, 500);
			msg = $"Mở Rương Tiếp Tế: nhận +1 {AetherCircuitState.Instance.FindGem(gemId)?.Name ?? gemId} & +500 Vàng!";
		}

		GD.Print($"[Inventory] {msg}");
		ShowToast(msg, 2.6f);
		TaloService.Instance?.TrackEvent("inventory_chest_opened", new Dictionary<string, string> { ["item_id"] = itemId });

		await CloudSaveCoordinator.SaveInventoryAsync();
		if (aetherChanged) await CloudSaveCoordinator.SaveAetherAsync();
	}

	private async void OnSellPressed()
	{
		if (_selectedEntry == null) return;

		int rewardGold = _selectedEntry.SellGold;
		string itemName = _selectedEntry.Name;

		if (_selectedEntry.IsAetherGem)
		{
			string gemId = _selectedEntry.Key["gem:".Length..];
			if (!AetherCircuitState.Instance.TryAdjustSavedGem(gemId, -1))
			{
				ShowToast($"Không đủ {itemName} để bán.");
				return;
			}

			TaloService.Instance?.TryAdjustCurrencyAndSync(CurrencyType.Gold, rewardGold);
			ShowToast($"Đã bán 1 {itemName} (+{PlayerProfileState.FormatAmount(rewardGold)} Vàng)!");
			await CloudSaveCoordinator.SaveAetherAsync();
			return;
		}

		if (!InventoryState.Instance.TryConsumeItem(_selectedEntry.Key, 1))
		{
			ShowToast($"Không đủ {itemName} để bán.");
			return;
		}

		if (TaloService.Instance != null) TaloService.Instance.TryAdjustCurrencyAndSync(CurrencyType.Gold, rewardGold);
		else PlayerProfileState.Instance.AddCurrency(CurrencyType.Gold, rewardGold);

		string msg = $"Đã bán 1 {itemName} (+{PlayerProfileState.FormatAmount(rewardGold)} Vàng)!";
		GD.Print($"[Inventory] {msg}");
		ShowToast(msg);
		await CloudSaveCoordinator.SaveInventoryAsync();
	}

	private async void SyncInventoryFromTaloAsync()
	{
		await CloudSaveCoordinator.PullInventoryFromCloudAsync();
	}

	private void RefreshAllButtonPivots()
	{
		CenterButtonPivot(_btnBack);
		CenterTopBarButtonPivots();
		CenterButtonPivot(_btnSell);
		CenterButtonPivot(_btnPrimaryAction);

		foreach (Button belt in _beltButtons) CenterButtonPivot(belt);
		foreach (Button tab in _filterTabs.Values) CenterButtonPivot(tab);
	}
}
