using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Godot3DArena.Core;
using Godot3DArena.Services;

namespace Godot3DArena.UI;

/// <summary>
/// Controller dieu phoi man hinh Mach Aether (res://scenes/ui/AetherCircuit.tscn).
/// Ke thua BaseUiScreenController + Composition voi CurrencyTopBarBinder & CloudSaveCoordinator.
/// </summary>
public partial class AetherCircuitController : BaseUiScreenController
{
	[ExportCategory("Scene Navigation")]
	[Export(PropertyHint.File, "*.tscn")]
	public string LobbyScenePath { get; set; } = "res://scenes/ui/Lobby.tscn";

	private static readonly HashSet<string> DefaultVisibleGemIds = new(StringComparer.OrdinalIgnoreCase)
	{
		"menh_1", "menh_2", "menh_3", "menh_4", "menh_5",
		"vatly_1", "vatly_2", "vatly_3", "vatly_4", "vatly_5",
		"gio_1", "gio_2", "gio_3", "gio_4", "gio_5",
		"tg_1", "tg_2", "tg_3", "tg_4", "tg_5",
		"hoa_1", "hoa_2", "hoa_3", "hoa_4", "hoa_5",
		"set_1", "set_2", "set_3", "set_4", "set_5"
	};

	private enum GemFilterMode { All, Attack, Magic, Defense }
	private sealed record GemCardUi(Button RootButton, Label TitleLabel, Label CountLabel, Label DescLabel);

	private Button _btnBack;
	private OptionButton _pageDropdown;
	private Button _tabAll;
	private Button _tabAtk;
	private Button _tabMagic;
	private Button _tabDef;
	private VBoxContainer _gemListVBox;

	private Button _btnCoreSlot;
	private readonly List<Button> _slotButtons = new();

	private Label _circuitLevelLabel;
	private Label _coreTitleLabel;
	private Label _coreDescLabel;
	private Label _valMagicDmg;
	private Label _valPhysDmg;
	private Label _valCooldown;
	private Label _valMaxHp;
	private Label _valCrit;
	private Label _valMoveSpeed;
	private Button _btnCraftGem;
	private Button _btnSaveCircuit;

	private readonly Dictionary<GemFilterMode, Button> _filterTabs = new();
	private readonly Dictionary<string, GemCardUi> _gemCards = new(StringComparer.OrdinalIgnoreCase);

	private int _currentPageIndex;
	private AetherPageData _workingPage;
	private Dictionary<string, int> _workingInventory;
	private GemFilterMode _activeFilter = GemFilterMode.All;
	private int _selectedSlotIndex = -1;
	private string _selectedGemId;
	private bool _isSavingCloud;

	private StyleBoxFlat _tabActiveStyle;
	private StyleBoxFlat _tabInactiveStyle;
	private StyleBoxFlat _gemCardNormalStyle;
	private StyleBoxFlat _gemCardSelectedStyle;
	private StyleBoxEmpty _slotEmptyStyle;
	private StyleBoxFlat _slotHoverStyle;
	private StyleBoxFlat _slotSelectedStyle;

	private static readonly Color ActiveTabFontColor = UiStyleFactory.GoldTextColor;
	private static readonly Color InactiveTabFontColor = new(0.752941f, 0.807843f, 0.901961f, 1f);

	public override void _Ready()
	{
		ResolveNodes();
		BuildCachedStyles();
		BuildToastNotification("AetherToastBanner", halfWidth: 270f, topOffset: 74f);
		InitializeSettingsOverlay(showLogoutButton: true);
		InitializeCurrencyTopBar();

		CloudSaveCoordinator.LoadAetherLocalIfPresent();

		BindTopBar();
		BindFilterTabs();
		BuildGemInventoryCards();
		BindCircuitSlots();
		BindActionButton(_btnCraftGem, OnCraftGemPressed, ButtonHoverScale);
		BindActionButton(_btnSaveCircuit, OnSaveCircuitPressed, 1.04f);

		_workingInventory = AetherCircuitState.Instance.GetInventoryWorkingCopy();
		LoadPage(AetherCircuitState.Instance.ActivePageIndex, showFeedback: false);
		ApplyFilter(GemFilterMode.All);

		AetherCircuitState.Instance.StateReloaded += OnCloudStateReloaded;
		SyncAetherFromTaloAsync();
		CallDeferred(nameof(RefreshAllButtonPivots));
	}

	protected override void OnScreenExit()
	{
		AetherCircuitState.Instance.StateReloaded -= OnCloudStateReloaded;
	}

	private void ResolveNodes()
	{
		_btnBack = GetNodeOrNull<Button>("TopLeftHeader/BtnBack");
		_pageDropdown = GetNodeOrNull<OptionButton>("TopLeftHeader/PageDropdown");

		const string leftRoot = "LeftGemPanel/LeftVBox";
		_tabAll = GetNodeOrNull<Button>($"{leftRoot}/FilterTabRow/TabAll");
		_tabAtk = GetNodeOrNull<Button>($"{leftRoot}/FilterTabRow/TabAtk");
		_tabMagic = GetNodeOrNull<Button>($"{leftRoot}/FilterTabRow/TabMagic");
		_tabDef = GetNodeOrNull<Button>($"{leftRoot}/FilterTabRow/TabDef");
		_gemListVBox = GetNodeOrNull<VBoxContainer>($"{leftRoot}/GemScroll/GemListVBox");

		_btnCoreSlot = GetNodeOrNull<Button>("CenterCircuitArea/BtnCoreSlot");

		_slotButtons.Clear();
		for (int i = 0; i < AetherCircuitState.SlotCount; i++)
		{
			Button slotBtn = GetNodeOrNull<Button>($"CenterCircuitArea/Slot{i:00}");
			if (slotBtn != null) _slotButtons.Add(slotBtn);
		}

		const string rightPanel = "RightStatsArea/StatsPanel/StatsVBox";
		_circuitLevelLabel = GetNodeOrNull<Label>($"{rightPanel}/StatsHeaderRow/CircuitLevelBadge/LevelValue");
		_coreTitleLabel = GetNodeOrNull<Label>($"{rightPanel}/CoreHighlightCard/CoreCardVBox/CoreTitleLabel");
		_coreDescLabel = GetNodeOrNull<Label>($"{rightPanel}/CoreHighlightCard/CoreCardVBox/CoreDescLabel");
		_valMagicDmg = GetNodeOrNull<Label>($"{rightPanel}/StatsListVBox/StatMagicDmg/Value");
		_valPhysDmg = GetNodeOrNull<Label>($"{rightPanel}/StatsListVBox/StatPhysDmg/Value");
		_valCooldown = GetNodeOrNull<Label>($"{rightPanel}/StatsListVBox/StatCooldown/Value");
		_valMaxHp = GetNodeOrNull<Label>($"{rightPanel}/StatsListVBox/StatMaxHp/Value");
		_valCrit = GetNodeOrNull<Label>($"{rightPanel}/StatsListVBox/StatCrit/Value");
		_valMoveSpeed = GetNodeOrNull<Label>($"{rightPanel}/StatsListVBox/StatMoveSpeed/Value");
		_btnCraftGem = GetNodeOrNull<Button>($"{rightPanel}/BtnCraftGem");
		_btnSaveCircuit = GetNodeOrNull<Button>("RightStatsArea/BtnSaveCircuit");
	}

	private void BuildCachedStyles()
	{
		_tabActiveStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.180392f, 0.243137f, 0.388235f, 0.98f),
			new Color(0.952941f, 0.788235f, 0.411765f, 1f), 2, 8, marginH: 8, marginV: 4);

		_tabInactiveStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.0862745f, 0.129412f, 0.231373f, 0.6f),
			new Color(0.282353f, 0.352941f, 0.494118f, 0.5f), 1, 8, marginH: 8, marginV: 4);

		_gemCardNormalStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.105882f, 0.156863f, 0.278431f, 0.94f),
			new Color(0.321569f, 0.419608f, 0.6f, 0.9f), 1, 10, marginH: 11, marginV: 8);

		_gemCardSelectedStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.160784f, 0.239216f, 0.411765f, 0.98f),
			new Color(0.992157f, 0.878431f, 0.466667f, 1f), 2, 10, marginH: 11, marginV: 8,
			shadowSize: 5, shadowColor: new Color(0.952941f, 0.788235f, 0.411765f, 0.35f), shadowOffset: Vector2.Zero);

		_slotEmptyStyle = new StyleBoxEmpty();

		_slotHoverStyle = UiStyleFactory.CreateFlatBox(
			new Color(1f, 0.89f, 0.45f, 0.16f), new Color(1f, 0.92f, 0.55f, 0.88f), 2, 22);

		_slotSelectedStyle = UiStyleFactory.CreateFlatBox(
			new Color(1f, 0.90f, 0.42f, 0.24f), new Color(1f, 0.95f, 0.62f, 1f), 3, 22,
			shadowSize: 7, shadowColor: new Color(1f, 0.84f, 0.30f, 0.48f), shadowOffset: Vector2.Zero);
	}

	private void BindTopBar()
	{
		BindActionButton(_btnBack, () => NavigateToScene(LobbyScenePath, "scene sảnh chính"), 1.08f);

		if (_pageDropdown != null)
		{
			_pageDropdown.FocusMode = FocusModeEnum.None;
			_pageDropdown.MouseDefaultCursorShape = CursorShape.PointingHand;
			RefreshPageDropdownItems();
			_pageDropdown.ItemSelected += index => LoadPage((int)index, showFeedback: true);
		}
	}

	private void RefreshPageDropdownItems()
	{
		if (_pageDropdown == null) return;
		_pageDropdown.Clear();
		for (int i = 0; i < AetherCircuitState.Instance.PageCount; i++)
		{
			_pageDropdown.AddItem(AetherCircuitState.Instance.GetPageName(i), i);
		}
	}

	private void LoadPage(int pageIndex, bool showFeedback)
	{
		_currentPageIndex = Math.Clamp(pageIndex, 0, AetherCircuitState.Instance.PageCount - 1);
		_workingPage = AetherCircuitState.Instance.GetWorkingCopy(_currentPageIndex);
		_selectedSlotIndex = -1;

		if (_pageDropdown != null && _pageDropdown.Selected != _currentPageIndex)
		{
			_pageDropdown.Select(_currentPageIndex);
		}

		RefreshBoardVisuals();
		RefreshStatsPanel();
		RefreshGemInventoryVisuals();

		if (showFeedback) ShowToast($"Đã chuyển sang {_workingPage.PageName}");
	}

	private void BindFilterTabs()
	{
		RegisterFilterTab(GemFilterMode.All, _tabAll);
		RegisterFilterTab(GemFilterMode.Attack, _tabAtk);
		RegisterFilterTab(GemFilterMode.Magic, _tabMagic);
		RegisterFilterTab(GemFilterMode.Defense, _tabDef);
	}

	private void RegisterFilterTab(GemFilterMode filter, Button tabButton)
	{
		if (tabButton == null) return;
		_filterTabs[filter] = tabButton;
		BindActionButton(tabButton, () => ApplyFilter(filter), ButtonHoverScale);
	}

	private void ApplyFilter(GemFilterMode filter)
	{
		_activeFilter = filter;
		foreach (KeyValuePair<GemFilterMode, Button> pair in _filterTabs)
		{
			bool isActive = pair.Key == filter;
			pair.Value.AddThemeStyleboxOverride("normal", isActive ? _tabActiveStyle : _tabInactiveStyle);
			pair.Value.AddThemeStyleboxOverride("hover", _tabActiveStyle);
			pair.Value.AddThemeStyleboxOverride("pressed", _tabActiveStyle);
			pair.Value.AddThemeColorOverride("font_color", isActive ? ActiveTabFontColor : InactiveTabFontColor);
		}

		RefreshGemInventoryVisuals();
	}

	private void BuildGemInventoryCards()
	{
		if (_gemListVBox == null) return;
		foreach (Node child in _gemListVBox.GetChildren()) child.QueueFree();
		_gemCards.Clear();

		foreach (AetherGemDefinition gem in AetherCircuitState.Instance.GemCatalog)
		{
			GemCardUi cardUi = CreateGemCardNode(gem);
			_gemListVBox.AddChild(cardUi.RootButton);
			_gemCards[gem.Id] = cardUi;
			BindActionButton(cardUi.RootButton, () => OnGemCardPressed(gem), 1.02f);
		}
	}

	private GemCardUi CreateGemCardNode(AetherGemDefinition gem)
	{
		(Color fill, Color border, Color descColor) = GetGemVisualColors(gem.Id);

		var btn = new Button
		{
			Name = $"GemCard_{gem.Id}",
			CustomMinimumSize = new Vector2(0f, 74f)
		};
		btn.AddThemeStyleboxOverride("normal", _gemCardNormalStyle);
		btn.AddThemeStyleboxOverride("hover", _gemCardSelectedStyle);
		btn.AddThemeStyleboxOverride("pressed", _gemCardSelectedStyle);

		var row = new HBoxContainer
		{
			AnchorRight = 1f, AnchorBottom = 1f,
			OffsetLeft = 10f, OffsetTop = 8f, OffsetRight = -10f, OffsetBottom = -8f,
			MouseFilter = MouseFilterEnum.Ignore
		};
		row.AddThemeConstantOverride("separation", 10);
		btn.AddChild(row);

		var badge = new PanelContainer
		{
			CustomMinimumSize = new Vector2(48f, 48f),
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		badge.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(fill, border, 2, 14, shadowSize: 4));
		row.AddChild(badge);

		Texture2D gemIcon = UiIconHelper.Load(gem.IconPath);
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
			var tierLabel = new Label
			{
				Text = gem.TierRoman,
				HorizontalAlignment = HorizontalAlignment.Center,
				VerticalAlignment = VerticalAlignment.Center,
				MouseFilter = MouseFilterEnum.Ignore
			};
			tierLabel.AddThemeFontSizeOverride("font_size", 12);
			tierLabel.AddThemeColorOverride("font_color", Colors.White);
			badge.AddChild(tierLabel);
		}

		var infoCol = new VBoxContainer
		{
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			MouseFilter = MouseFilterEnum.Ignore
		};
		infoCol.AddThemeConstantOverride("separation", 2);
		row.AddChild(infoCol);

		var titleRow = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		infoCol.AddChild(titleRow);

		var titleLabel = new Label { Text = gem.Name, SizeFlagsHorizontal = SizeFlags.ExpandFill, MouseFilter = MouseFilterEnum.Ignore };
		titleLabel.AddThemeFontSizeOverride("font_size", 14);
		titleLabel.AddThemeColorOverride("font_color", new Color(0.972549f, 0.980392f, 0.988235f, 1f));
		titleRow.AddChild(titleLabel);

		var countLabel = new Label { Text = "x0", MouseFilter = MouseFilterEnum.Ignore };
		countLabel.AddThemeFontSizeOverride("font_size", 13);
		countLabel.AddThemeColorOverride("font_color", ActiveTabFontColor);
		titleRow.AddChild(countLabel);

		var descLabel = new Label { Text = gem.EffectSummary, MouseFilter = MouseFilterEnum.Ignore };
		descLabel.AddThemeFontSizeOverride("font_size", 12);
		descLabel.AddThemeColorOverride("font_color", descColor);
		infoCol.AddChild(descLabel);

		return new GemCardUi(btn, titleLabel, countLabel, descLabel);
	}

	private void OnGemCardPressed(AetherGemDefinition gem)
	{
		if (_selectedSlotIndex >= 0 && _selectedSlotIndex < _workingPage.SlotGemIds.Length)
		{
			bool ok = AetherCircuitState.Instance.TryEquipGem(_workingPage, _workingInventory, _selectedSlotIndex, gem.Id, out string msg);
			ShowToast(msg);
			if (ok)
			{
				_selectedSlotIndex = -1;
				_selectedGemId = null;
				RefreshBoardVisuals();
				RefreshStatsPanel();
				RefreshGemInventoryVisuals();
			}
			return;
		}

		_selectedGemId = string.Equals(_selectedGemId, gem.Id, StringComparison.OrdinalIgnoreCase) ? null : gem.Id;
		RefreshGemInventoryVisuals();

		if (_selectedGemId != null)
		{
			int owned = AetherCircuitState.Instance.GetGemCount(_workingInventory, gem.Id);
			string craftHint = !string.IsNullOrWhiteSpace(gem.UpgradeToId) ? $" hoặc bấm GHÉP NGỌC (cần {gem.CraftCost} viên)" : string.Empty;
			ShowToast($"Đã chọn {gem.Name} (kho: x{owned}) — bấm ổ trên vòng mạch để lắp{craftHint}.");
		}
	}

	private void RefreshGemInventoryVisuals()
	{
		if (_workingInventory == null) return;

		foreach (AetherGemDefinition gem in AetherCircuitState.Instance.GemCatalog)
		{
			if (!_gemCards.TryGetValue(gem.Id, out GemCardUi ui)) continue;

			int count = AetherCircuitState.Instance.GetGemCount(_workingInventory, gem.Id);
			bool matchesFilter = _activeFilter switch
			{
				GemFilterMode.All => true,
				GemFilterMode.Attack => gem.Branch == AetherGemBranch.Attack,
				GemFilterMode.Magic => gem.Branch == AetherGemBranch.Magic,
				GemFilterMode.Defense => gem.Branch == AetherGemBranch.Defense,
				_ => true
			};

			ui.RootButton.Visible = matchesFilter && (DefaultVisibleGemIds.Contains(gem.Id) || count > 0);
			ui.CountLabel.Text = $"x{count}";
			ui.CountLabel.AddThemeColorOverride("font_color", count > 0 ? ActiveTabFontColor : new Color(0.6f, 0.65f, 0.74f, 0.7f));
			ui.RootButton.Modulate = count > 0 ? Colors.White : new Color(0.76f, 0.78f, 0.84f, 0.82f);

			bool selected = string.Equals(gem.Id, _selectedGemId, StringComparison.OrdinalIgnoreCase);
			ui.RootButton.AddThemeStyleboxOverride("normal", selected ? _gemCardSelectedStyle : _gemCardNormalStyle);
			ui.RootButton.AddThemeStyleboxOverride("hover", _gemCardSelectedStyle);
			ui.RootButton.AddThemeStyleboxOverride("pressed", _gemCardSelectedStyle);
		}
	}

	private void BindCircuitSlots()
	{
		BindActionButton(_btnCoreSlot, OnCoreSlotPressed, 1.06f);

		for (int i = 0; i < _slotButtons.Count; i++)
		{
			int slotIndex = i;
			BindActionButton(_slotButtons[i], () => OnCircuitSlotPressed(slotIndex), 1.08f);
		}
	}

	private void OnCoreSlotPressed()
	{
		AetherCoreDefinition nextCore = AetherCircuitState.Instance.GetNextCore(_workingPage.CoreId);
		_workingPage.CoreId = nextCore.Id;
		RefreshStatsPanel();
		ShowToast($"Đã đổi {nextCore.Title}");
		GD.Print($"[AetherCircuit] Doi Loi Aether -> {nextCore.Id}");
	}

	private void OnCircuitSlotPressed(int slotIndex)
	{
		if (slotIndex < 0 || slotIndex >= _workingPage.SlotGemIds.Length) return;

		if (!string.IsNullOrEmpty(_selectedGemId))
		{
			bool ok = AetherCircuitState.Instance.TryEquipGem(_workingPage, _workingInventory, slotIndex, _selectedGemId, out string msg);
			ShowToast(msg);
			if (ok)
			{
				_selectedGemId = null;
				_selectedSlotIndex = -1;
				RefreshBoardVisuals();
				RefreshStatsPanel();
				RefreshGemInventoryVisuals();
			}
			return;
		}

		if (_selectedSlotIndex == slotIndex)
		{
			if (AetherCircuitState.Instance.TryUnequipGem(_workingPage, _workingInventory, slotIndex, out string removedMsg))
			{
				_selectedSlotIndex = -1;
				RefreshBoardVisuals();
				RefreshStatsPanel();
				RefreshGemInventoryVisuals();
				ShowToast(removedMsg);
				return;
			}

			_selectedSlotIndex = -1;
			RefreshBoardVisuals();
			return;
		}

		_selectedSlotIndex = slotIndex;
		RefreshBoardVisuals();

		string currentGemId = _workingPage.SlotGemIds[slotIndex];
		if (string.IsNullOrEmpty(currentGemId))
		{
			ShowToast($"Đang chọn ổ trống #{slotIndex + 1} — chọn ngọc trong kho bên trái để lắp.");
		}
		else
		{
			AetherGemDefinition equipped = AetherCircuitState.Instance.FindGem(currentGemId);
			ShowToast($"Ổ #{slotIndex + 1}: {equipped?.Name} (chọn ngọc trái để thay, hoặc bấm lại ổ để tháo về kho).");
		}
	}

	private void RefreshBoardVisuals()
	{
		if (_workingPage == null) return;

		for (int i = 0; i < _slotButtons.Count && i < _workingPage.SlotGemIds.Length; i++)
		{
			Button slotBtn = _slotButtons[i];
			bool isSelected = i == _selectedSlotIndex;
			AetherGemDefinition gem = AetherCircuitState.Instance.FindGem(_workingPage.SlotGemIds[i]);

			if (gem == null)
			{
				slotBtn.Icon = null;
				slotBtn.Text = "+";
				slotBtn.TooltipText = $"Ổ trống #{i + 1}";
				slotBtn.AddThemeStyleboxOverride("normal", isSelected ? _slotSelectedStyle : _slotEmptyStyle);
				slotBtn.AddThemeStyleboxOverride("hover", isSelected ? _slotSelectedStyle : _slotHoverStyle);
				slotBtn.AddThemeStyleboxOverride("pressed", _slotSelectedStyle);
				slotBtn.AddThemeColorOverride("font_color", isSelected ? ActiveTabFontColor : new Color(0.95f, 0.79f, 0.41f, 0.68f));
			}
			else
			{
				Texture2D gemIcon = UiIconHelper.Load(gem.IconPath);
				if (gemIcon != null)
				{
					slotBtn.Icon = gemIcon;
					slotBtn.ExpandIcon = true;
					slotBtn.IconAlignment = HorizontalAlignment.Center;
					slotBtn.Text = string.Empty;
				}
				else
				{
					slotBtn.Icon = null;
					slotBtn.Text = gem.ShortLabel;
				}

				slotBtn.TooltipText = $"{gem.Name} ({gem.EffectSummary})";
				slotBtn.AddThemeStyleboxOverride("normal", isSelected ? _slotSelectedStyle : (StyleBox)_slotEmptyStyle);
				slotBtn.AddThemeStyleboxOverride("hover", isSelected ? _slotSelectedStyle : _slotHoverStyle);
				slotBtn.AddThemeStyleboxOverride("pressed", _slotSelectedStyle);
				slotBtn.AddThemeColorOverride("font_color", Colors.White);
			}
		}
	}

	private static (Color Fill, Color Border, Color DescColor) GetGemVisualColors(string gemId)
	{
		if (string.IsNullOrWhiteSpace(gemId))
			return (new Color(0.16f, 0.24f, 0.4f, 0.95f), new Color(0.85f, 0.65f, 0.29f, 1f), new Color(0.85f, 0.9f, 0.98f, 1f));
		if (gemId.StartsWith("menh_", StringComparison.OrdinalIgnoreCase))
			return (new Color(0.0627451f, 0.321569f, 0.168627f, 0.96f), new Color(0.321569f, 0.921569f, 0.490196f, 1f), new Color(0.654902f, 0.960784f, 0.776471f, 1f));
		if (gemId.StartsWith("vatly_", StringComparison.OrdinalIgnoreCase))
			return (new Color(0.168627f, 0.188235f, 0.301961f, 0.96f), new Color(0.752941f, 0.807843f, 0.988235f, 1f), new Color(0.831373f, 0.878431f, 0.996078f, 1f));
		if (gemId.StartsWith("gio_", StringComparison.OrdinalIgnoreCase))
			return (new Color(0.0705882f, 0.239216f, 0.478431f, 0.96f), new Color(0.380392f, 0.788235f, 0.992157f, 1f), new Color(0.647059f, 0.917647f, 0.988235f, 1f));
		if (gemId.StartsWith("tg_", StringComparison.OrdinalIgnoreCase))
			return (new Color(0.380392f, 0.247059f, 0.0470588f, 0.96f), new Color(0.988235f, 0.807843f, 0.278431f, 1f), new Color(0.992157f, 0.878431f, 0.568627f, 1f));
		if (gemId.StartsWith("hoa_", StringComparison.OrdinalIgnoreCase))
			return (new Color(0.45098f, 0.0862745f, 0.12549f, 0.96f), new Color(0.988235f, 0.427451f, 0.427451f, 1f), new Color(0.992157f, 0.721569f, 0.721569f, 1f));
		if (gemId.StartsWith("set_", StringComparison.OrdinalIgnoreCase))
			return (new Color(0.243137f, 0.109804f, 0.431373f, 0.96f), new Color(0.752941f, 0.517647f, 0.988235f, 1f), new Color(0.847059f, 0.705882f, 0.996078f, 1f));

		return (new Color(0.16f, 0.24f, 0.4f, 0.95f), new Color(0.85f, 0.65f, 0.29f, 1f), new Color(0.85f, 0.9f, 0.98f, 1f));
	}

	private void RefreshStatsPanel()
	{
		if (_workingPage == null) return;

		AetherTotalStats stats = AetherCircuitState.Instance.CalculateStats(_workingPage);
		AetherCoreDefinition core = AetherCircuitState.Instance.GetCoreById(_workingPage.CoreId);

		if (_circuitLevelLabel != null) _circuitLevelLabel.Text = $"Cấp Mạch: {stats.CircuitLevel} / {stats.MaxCircuitLevel}";
		if (_coreTitleLabel != null) _coreTitleLabel.Text = core.Title;
		if (_coreDescLabel != null) _coreDescLabel.Text = core.Description;

		if (_btnCoreSlot != null)
		{
			Texture2D coreTex = UiIconHelper.Load(core.IconPath);
			if (coreTex != null)
			{
				_btnCoreSlot.Icon = coreTex;
				_btnCoreSlot.ExpandIcon = true;
				_btnCoreSlot.IconAlignment = HorizontalAlignment.Center;
				_btnCoreSlot.Text = string.Empty;
				_btnCoreSlot.TooltipText = $"{core.Title} — {core.Description} (Bấm để đổi Lõi)";
			}
			else
			{
				_btnCoreSlot.Icon = null;
				_btnCoreSlot.Text = "LÕI";
			}
		}

		if (_valMagicDmg != null) _valMagicDmg.Text = $"+{stats.MagicDamage}";
		if (_valPhysDmg != null) _valPhysDmg.Text = $"+{stats.PhysicalDamage}";
		if (_valCooldown != null) _valCooldown.Text = $"+{stats.CooldownReductionPct:0.#}%";
		if (_valMaxHp != null) _valMaxHp.Text = $"+{stats.MaxHp}";
		if (_valCrit != null) _valCrit.Text = $"+{stats.CritChancePct:0.#}%";
		if (_valMoveSpeed != null) _valMoveSpeed.Text = $"+{stats.MoveSpeedPct:0.#}%";
	}

	private async void OnCraftGemPressed()
	{
		if (_isSavingCloud) return;

		string sourceId = !string.IsNullOrWhiteSpace(_selectedGemId)
			? _selectedGemId
			: AetherCircuitState.Instance.FindFirstCraftableGemId(_workingInventory);

		if (!AetherCircuitState.Instance.TryCraftGem(_workingInventory, sourceId, out AetherGemDefinition newGem, out string craftMsg))
		{
			ShowToast(craftMsg);
			return;
		}

		_selectedGemId = newGem.Id;
		RefreshGemInventoryVisuals();
		ShowToast(craftMsg);
		GD.Print($"[AetherCircuit] {craftMsg}");
		await PersistToLocalAndTaloAsync(craftMsg);
	}

	private async void OnSaveCircuitPressed()
	{
		if (_isSavingCloud) return;
		AetherTotalStats stats = AetherCircuitState.Instance.CalculateStats(_workingPage);
		await PersistToLocalAndTaloAsync($"Đã lưu {_workingPage.PageName} (Cấp Mạch {stats.CircuitLevel}/{stats.MaxCircuitLevel})");
	}

	private async Task PersistToLocalAndTaloAsync(string actionSummary)
	{
		_isSavingCloud = true;
		if (_btnSaveCircuit != null) _btnSaveCircuit.Disabled = true;
		if (_btnCraftGem != null) _btnCraftGem.Disabled = true;

		AetherCircuitState.Instance.CommitState(_currentPageIndex, _workingPage, _workingInventory);
		AuthActionResult cloudResult = await CloudSaveCoordinator.SaveAetherAsync();
		if (!IsInstanceValid(this)) return;

		string finalMessage = cloudResult.Success
			? $"{actionSummary} — đã đồng bộ Talo Cloud!"
			: $"{actionSummary} ({cloudResult.Message}).";

		_isSavingCloud = false;
		if (_btnSaveCircuit != null) _btnSaveCircuit.Disabled = false;
		if (_btnCraftGem != null) _btnCraftGem.Disabled = false;

		GD.Print($"[AetherCircuit] {finalMessage}");
		ShowToast(finalMessage, 2.6f);
	}

	private async void SyncAetherFromTaloAsync()
	{
		await CloudSaveCoordinator.PullAetherFromCloudAsync();
	}

	private void OnCloudStateReloaded()
	{
		if (!IsInstanceValid(this)) return;
		_workingInventory = AetherCircuitState.Instance.GetInventoryWorkingCopy();
		RefreshPageDropdownItems();
		LoadPage(AetherCircuitState.Instance.ActivePageIndex, showFeedback: false);
	}

	private void RefreshAllButtonPivots()
	{
		CenterButtonPivot(_btnBack);
		CenterTopBarButtonPivots();
		CenterButtonPivot(_btnCoreSlot);
		CenterButtonPivot(_btnCraftGem);
		CenterButtonPivot(_btnSaveCircuit);

		foreach (Button tab in _filterTabs.Values) CenterButtonPivot(tab);
		foreach (GemCardUi card in _gemCards.Values) CenterButtonPivot(card.RootButton);
		foreach (Button slot in _slotButtons) CenterButtonPivot(slot);
	}
}
