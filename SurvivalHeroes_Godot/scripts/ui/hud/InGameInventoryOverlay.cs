using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Godot3DArena.Core;

namespace Godot3DArena.UI;

/// <summary>
/// Giao dien INVENTORY [Tab] + GROUND / NEARBY:
/// - Tooltip chi hien khi con tro chuot tro truc tiep vao item (an ngay khi roi chuot).
/// - 8 o trang bi chuan (1 o Weapon ben trai + Necklace + Ring; 5 o Giap ben phai).
/// - Khi trang bi vu khi/giap: doi nen slot sang slot_equipped_bg.png (an hinh thanh kiem/giap chim phia duoi).
/// - Cac nut Sort All / Consumables / Materials loc vat pham dua tren HiddenItemTag gan ngam trong tung item.
/// </summary>
public partial class InGameInventoryOverlay : Control
{
	private const string InvFramePath = "res://assets/ui/hud/inventory_window_frame.png";
	private const string GroundFramePath = "res://assets/ui/hud/ground_loot_frame.png";
	private const string GroundRowPath = "res://assets/ui/hud/ground_item_row.png";
	private const string SlotBackpackPath = "res://assets/ui/hud/slot_backpack.png";
	private const string SlotLockedPath = "res://assets/ui/hud/slot_locked.png";
	private const string SlotEquippedBgPath = "res://assets/ui/hud/slot_equipped_bg.png";
	private const string TooltipFramePath = "res://assets/ui/hud/item_tooltip_frame.png";

	public event Action CloseRequested;
	public event Action<string> StatusToastRequested;

	private sealed class GearSlotView
	{
		public TextureRect BgRect { get; init; }
		public Texture2D EmptySilhouetteTex { get; init; }
		public TextureRect EquippedIconRect { get; init; }
		public Button HitButton { get; init; }
	}

	private MatchTelemetryState _telemetry;

	private Label _groundHeaderLbl;
	private VBoxContainer _groundListBox;

	private Label _goldHeaderLbl;
	private Label _shardsHeaderLbl;
	private Label _playerNameLvLbl;
	private Label _statHpLbl;
	private Label _statArmorLbl;
	private Label _statAtkLbl;
	private Label _statCritLbl;

	private readonly Dictionary<string, GearSlotView> _gearSlots = new(StringComparer.OrdinalIgnoreCase);
	private Texture2D _equippedSlotBgTex;

	private Label _backpackHeaderLbl;
	private GridContainer _backpackGrid;
	private StyleBox _backpackSlotStyle;
	private StyleBox _groundRowStyle;

	private HiddenItemTag _activeFilterTag = HiddenItemTag.None;
	private Button _btnFilterAll;
	private Button _btnFilterConsumables;
	private Button _btnFilterMaterials;
	private StyleBoxFlat _filterActiveStyle;
	private StyleBoxFlat _filterInactiveStyle;

	private Control _tooltipRoot;
	private TextureRect _tooltipIcon;
	private Label _tooltipTitle;
	private Label _tooltipSub;
	private Label _tooltipDesc;
	private Label _tooltipMeta;

	private MatchItemStack _selectedStack;
	private MatchItemStack _hoveredStack;

	public void Initialize(MatchTelemetryState telemetry)
	{
		_telemetry = telemetry;
		if (_telemetry != null) _telemetry.InventoryUpdated += RefreshAll;
	}

	public override void _ExitTree()
	{
		if (_telemetry != null) _telemetry.InventoryUpdated -= RefreshAll;
	}

	public override void _Ready()
	{
		Name = "InGameInventoryOverlay";
		Visible = false;
		MouseFilter = MouseFilterEnum.Stop;
		SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		VisibilityChanged += () =>
		{
			if (!Visible)
			{
				_hoveredStack = null;
				if (_tooltipRoot != null) _tooltipRoot.Visible = false;
			}
			else
			{
				_hoveredStack = null;
				RefreshTooltip();
			}
		};

		_equippedSlotBgTex = UiIconHelper.Load(SlotEquippedBgPath);

		Texture2D bpTex = UiIconHelper.Load(SlotBackpackPath);
		_backpackSlotStyle = bpTex != null
			? new StyleBoxTexture { Texture = bpTex }
			: UiStyleFactory.CreateFlatBox(new Color(0.08f, 0.11f, 0.17f), new Color(0.32f, 0.38f, 0.48f), 1, 4);

		Texture2D rowTex = UiIconHelper.Load(GroundRowPath);
		_groundRowStyle = rowTex != null
			? new StyleBoxTexture { Texture = rowTex }
			: UiStyleFactory.CreateFlatBox(new Color(0.09f, 0.13f, 0.20f), new Color(0.32f, 0.40f, 0.54f), 1, 4);

		_filterActiveStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.24f, 0.27f, 0.34f, 0.96f),
			UiStyleFactory.GoldTextColor, 2, 5, 8, 3);
		_filterInactiveStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.13f, 0.17f, 0.24f, 0.95f),
			new Color(0.30f, 0.37f, 0.48f, 0.85f), 1, 5, 8, 3);

		BuildLayout();
		UpdateFilterButtonStyles();
	}

	public override void _Input(InputEvent @event)
	{
		if (!Visible || _telemetry == null || @event is not InputEventKey key || !key.Pressed || key.Echo) return;

		Key k = key.Keycode != Key.None ? key.Keycode : key.PhysicalKeycode;
		if (k == Key.F)
		{
			if (_telemetry.GroundLoot.Count > 0 && _telemetry.TryLootGroundItem(0, out string msg))
				StatusToastRequested?.Invoke(msg);
			else
				StatusToastRequested?.Invoke("Không có vật phẩm / rương nào gần đây để nhặt.");
			GetViewport().SetInputAsHandled();
			return;
		}

		MatchItemStack targetForHotbar = _hoveredStack ?? _selectedStack;
		if (targetForHotbar != null && k >= Key.Key1 && k <= Key.Key6)
		{
			int slotIdx = (int)(k - Key.Key1);
			_telemetry.EquipItemToHotbar(targetForHotbar, slotIdx);
			StatusToastRequested?.Invoke($"Đã gắn {targetForHotbar.Name} vào ô [{slotIdx + 1}]!");
			GetViewport().SetInputAsHandled();
		}
	}

	public void SetFilterTag(HiddenItemTag filterTag)
	{
		_activeFilterTag = filterTag;
		if (filterTag == HiddenItemTag.None)
		{
			_telemetry?.SortBackpackByRarity();
		}
		_hoveredStack = null;
		UpdateFilterButtonStyles();
		RefreshBackpackGrid();
		RefreshTooltip();
	}

	public void RefreshLiveStats()
	{
		if (!IsInstanceValid(this) || !Visible || _telemetry == null) return;
		if (_goldHeaderLbl != null) _goldHeaderLbl.Text = $"Gold: {_telemetry.MatchGoldEarned:N0}";
		if (_shardsHeaderLbl != null) _shardsHeaderLbl.Text = $"Shards: {_telemetry.ShardsGathered}";
		if (_statHpLbl != null) _statHpLbl.Text = $"♥\n{_telemetry.MaxHp}";
		if (_statArmorLbl != null) _statArmorLbl.Text = $"🛡\n{_telemetry.EffectiveDefense}";
		if (_statAtkLbl != null) _statAtkLbl.Text = $"⚔\n{_telemetry.EffectiveAttackDamage}";
		if (_statCritLbl != null) _statCritLbl.Text = $"✦\n{_telemetry.CritRatePct}%";
	}

	public void RefreshAll()
	{
		if (!IsInstanceValid(this) || _telemetry == null) return;

		if (_goldHeaderLbl != null) _goldHeaderLbl.Text = $"Gold: {_telemetry.MatchGoldEarned:N0}";
		if (_shardsHeaderLbl != null) _shardsHeaderLbl.Text = $"Shards: {_telemetry.ShardsGathered}";
		if (_playerNameLvLbl != null)
		{
			string pName = _telemetry.SquadMembers.Count > 0 ? _telemetry.SquadMembers[0].Name : "Player";
			_playerNameLvLbl.Text = $"{pName}\nLv.{_telemetry.HeroLevel}";
		}

		if (_statHpLbl != null) _statHpLbl.Text = $"♥\n{_telemetry.MaxHp}";
		if (_statArmorLbl != null) _statArmorLbl.Text = $"🛡\n{_telemetry.EffectiveDefense}";
		if (_statAtkLbl != null) _statAtkLbl.Text = $"⚔\n{_telemetry.EffectiveAttackDamage}";
		if (_statCritLbl != null) _statCritLbl.Text = $"✦\n{_telemetry.CritRatePct}%";

		foreach ((string key, GearSlotView slotView) in _gearSlots)
		{
			if (_telemetry.EquippedGear.TryGetValue(key, out MatchItemStack eq) && eq != null)
			{
				slotView.BgRect.Texture = _equippedSlotBgTex ?? slotView.EmptySilhouetteTex;
				slotView.EquippedIconRect.Texture = UiIconHelper.Load(eq.IconPath);
				slotView.EquippedIconRect.Visible = true;
			}
			else
			{
				slotView.BgRect.Texture = slotView.EmptySilhouetteTex;
				slotView.EquippedIconRect.Texture = null;
				slotView.EquippedIconRect.Visible = false;
			}
		}

		if (_hoveredStack != null &&
			!_telemetry.Backpack.Contains(_hoveredStack) &&
			!_telemetry.GroundLoot.Contains(_hoveredStack) &&
			!_telemetry.EquippedGear.Values.Contains(_hoveredStack))
		{
			_hoveredStack = null;
		}

		RefreshGroundList();
		RefreshBackpackGrid();
		RefreshTooltip();
	}

	private void BuildLayout()
	{
		var dim = new ColorRect { Color = new Color(0.03f, 0.05f, 0.09f, 0.45f) };
		AddChild(dim);
		dim.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		var groundRoot = new Control { Name = "GroundLootPanel" };
		AddChild(groundRoot);
		groundRoot.OffsetLeft = 8f;
		groundRoot.OffsetTop = 232f;
		groundRoot.OffsetRight = 182f;
		groundRoot.OffsetBottom = 532f;

		var groundFrame = new TextureRect
		{
			Texture = UiIconHelper.Load(GroundFramePath),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.Scale
		};
		groundRoot.AddChild(groundFrame);
		groundFrame.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		_groundHeaderLbl = new Label { Text = "GROUND / NEARBY (0 Items)", VerticalAlignment = VerticalAlignment.Center };
		_groundHeaderLbl.AddThemeFontSizeOverride("font_size", 10);
		_groundHeaderLbl.AddThemeColorOverride("font_color", Colors.White);
		groundRoot.AddChild(_groundHeaderLbl);
		_groundHeaderLbl.OffsetLeft = 8f;
		_groundHeaderLbl.OffsetTop = 5f;
		_groundHeaderLbl.OffsetRight = 168f;
		_groundHeaderLbl.OffsetBottom = 24f;

		var groundScroll = new ScrollContainer { HorizontalScrollMode = ScrollContainer.ScrollMode.Disabled };
		groundRoot.AddChild(groundScroll);
		groundScroll.OffsetLeft = 7f;
		groundScroll.OffsetTop = 28f;
		groundScroll.OffsetRight = 167f;
		groundScroll.OffsetBottom = 292f;

		_groundListBox = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_groundListBox.AddThemeConstantOverride("separation", 4);
		groundScroll.AddChild(_groundListBox);

		var invRoot = new Control { Name = "InventoryWindow" };
		AddChild(invRoot);
		invRoot.AnchorLeft = 0.5f;
		invRoot.AnchorRight = 0.5f;
		invRoot.AnchorTop = 0.5f;
		invRoot.AnchorBottom = 0.5f;
		invRoot.OffsetLeft = -390f;
		invRoot.OffsetRight = 394f;
		invRoot.OffsetTop = -238f;
		invRoot.OffsetBottom = 220f;

		var invFrame = new TextureRect
		{
			Name = "InventoryFrameTex",
			Texture = UiIconHelper.Load(InvFramePath),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.Scale
		};
		invRoot.AddChild(invFrame);
		invFrame.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		var goldHeaderIcon = new TextureRect
		{
			Texture = UiIconHelper.Load("res://assets/ui/icons/ui/currency_gold.png"),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
			MouseFilter = MouseFilterEnum.Ignore
		};
		invRoot.AddChild(goldHeaderIcon);
		goldHeaderIcon.OffsetLeft = 420f;
		goldHeaderIcon.OffsetTop = 23f;
		goldHeaderIcon.OffsetRight = 440f;
		goldHeaderIcon.OffsetBottom = 43f;

		_goldHeaderLbl = new Label { Text = "Gold: 350", VerticalAlignment = VerticalAlignment.Center };
		_goldHeaderLbl.AddThemeFontSizeOverride("font_size", 12);
		_goldHeaderLbl.AddThemeColorOverride("font_color", UiStyleFactory.GoldTextColor);
		invRoot.AddChild(_goldHeaderLbl);
		_goldHeaderLbl.OffsetLeft = 444f;
		_goldHeaderLbl.OffsetTop = 21f;
		_goldHeaderLbl.OffsetRight = 540f;
		_goldHeaderLbl.OffsetBottom = 46f;

		_shardsHeaderLbl = new Label { Text = "Shards: 18", VerticalAlignment = VerticalAlignment.Center };
		_shardsHeaderLbl.AddThemeFontSizeOverride("font_size", 12);
		_shardsHeaderLbl.AddThemeColorOverride("font_color", new Color(0.76f, 0.86f, 0.98f));
		invRoot.AddChild(_shardsHeaderLbl);
		_shardsHeaderLbl.OffsetLeft = 544f;
		_shardsHeaderLbl.OffsetTop = 21f;
		_shardsHeaderLbl.OffsetRight = 640f;
		_shardsHeaderLbl.OffsetBottom = 46f;

		var btnCloseX = new Button { Flat = true, FocusMode = FocusModeEnum.None, MouseDefaultCursorShape = CursorShape.PointingHand };
		invRoot.AddChild(btnCloseX);
		btnCloseX.OffsetLeft = 648f;
		btnCloseX.OffsetTop = 10f;
		btnCloseX.OffsetRight = 780f;
		btnCloseX.OffsetBottom = 46f;
		btnCloseX.Pressed += () => CloseRequested?.Invoke();

		BuildCharacterAndGearSlots(invRoot);
		BuildBackpackArea(invRoot);
		BuildFloatingTooltip();
	}

	private void BuildCharacterAndGearSlots(Control invRoot)
	{
		if (HeroSelectState.Instance.SelectedClass == HeroClassType.Mage)
		{
			var svc = new SubViewportContainer { Stretch = true, MouseFilter = MouseFilterEnum.Ignore };
			invRoot.AddChild(svc);
			svc.OffsetLeft = 106f;
			svc.OffsetTop = 136f;
			svc.OffsetRight = 198f;
			svc.OffsetBottom = 342f;

			var sv = new SubViewport
			{
				TransparentBg = true,
				OwnWorld3D = true,
				HandleInputLocally = false,
				RenderTargetUpdateMode = SubViewport.UpdateMode.WhenVisible,
				Size = new Vector2I(184, 380)
			};
			svc.AddChild(sv);

			var cam = new Camera3D { Fov = 33f, Current = true };
			sv.AddChild(cam);
			cam.Position = new Vector3(0f, 1.32f, 5.55f);
			cam.LookAt(new Vector3(0f, 1.22f, 0f), Vector3.Up);

			sv.AddChild(new DirectionalLight3D { LightEnergy = 1.35f, RotationDegrees = new Vector3(-35f, 28f, 0f) });
			sv.AddChild(BuildMiniMageModel());
		}

		_playerNameLvLbl = new Label
		{
			Text = "Player\nLv.1",
			HorizontalAlignment = HorizontalAlignment.Center,
			VerticalAlignment = VerticalAlignment.Center
		};
		_playerNameLvLbl.AddThemeFontSizeOverride("font_size", 11);
		_playerNameLvLbl.AddThemeColorOverride("font_color", Colors.White);
		invRoot.AddChild(_playerNameLvLbl);
		_playerNameLvLbl.OffsetLeft = 108f;
		_playerNameLvLbl.OffsetTop = 346f;
		_playerNameLvLbl.OffsetRight = 196f;
		_playerNameLvLbl.OffsetBottom = 384f;

		AddSmallCaption(invRoot, "Weapon", 24f, 108f);
		AddGearSlot(invRoot, "weapon", "res://assets/ui/hud/slot_weapon.png", 24f, 124f, 52f, 54f);
		AddGearSlot(invRoot, "necklace", "res://assets/ui/hud/slot_necklace.png", 24f, 212f, 52f, 52f);
		AddGearSlot(invRoot, "ring", "res://assets/ui/hud/slot_ring.png", 24f, 298f, 52f, 52f);

		AddGearSlot(invRoot, "helm", "res://assets/ui/hud/slot_helm.png", 226f, 96f, 50f, 50f);
		AddGearSlot(invRoot, "chest", "res://assets/ui/hud/slot_chest.png", 226f, 156f, 50f, 50f);
		AddGearSlot(invRoot, "gloves", "res://assets/ui/hud/slot_gloves.png", 226f, 216f, 50f, 50f);
		AddGearSlot(invRoot, "pants", "res://assets/ui/hud/slot_pants.png", 226f, 276f, 50f, 50f);
		AddGearSlot(invRoot, "boots", "res://assets/ui/hud/slot_boots.png", 226f, 336f, 50f, 50f);

		var statRow = new HBoxContainer();
		statRow.AddThemeConstantOverride("separation", 6);
		invRoot.AddChild(statRow);
		statRow.OffsetLeft = 24f;
		statRow.OffsetTop = 396f;
		statRow.OffsetRight = 278f;
		statRow.OffsetBottom = 440f;

		_statHpLbl = CreateBottomStatBox(statRow, "♥\n120", new Color(0.96f, 0.52f, 0.52f));
		_statArmorLbl = CreateBottomStatBox(statRow, "🛡\n10", new Color(0.56f, 0.82f, 0.98f));
		_statAtkLbl = CreateBottomStatBox(statRow, "⚔\n25", new Color(0.98f, 0.78f, 0.42f));
		_statCritLbl = CreateBottomStatBox(statRow, "✦\n20%", new Color(0.84f, 0.62f, 0.98f));
	}

	private void BuildBackpackArea(Control invRoot)
	{
		var hdrPanel = new PanelContainer();
		hdrPanel.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(new Color(0.11f, 0.14f, 0.21f, 0.95f), new Color(0.24f, 0.30f, 0.42f, 0.7f), 1, 3, 10, 4));
		invRoot.AddChild(hdrPanel);
		hdrPanel.OffsetLeft = 306f;
		hdrPanel.OffsetTop = 64f;
		hdrPanel.OffsetRight = 766f;
		hdrPanel.OffsetBottom = 92f;

		_backpackHeaderLbl = new Label { Text = "BACKPACK (00/30 Slots)" };
		_backpackHeaderLbl.AddThemeFontSizeOverride("font_size", 11);
		_backpackHeaderLbl.AddThemeColorOverride("font_color", new Color(0.86f, 0.90f, 0.96f));
		hdrPanel.AddChild(_backpackHeaderLbl);

		_backpackGrid = new GridContainer { Columns = 6 };
		_backpackGrid.AddThemeConstantOverride("h_separation", 8);
		_backpackGrid.AddThemeConstantOverride("v_separation", 8);
		invRoot.AddChild(_backpackGrid);
		_backpackGrid.OffsetLeft = 308f;
		_backpackGrid.OffsetTop = 100f;
		_backpackGrid.OffsetRight = 766f;
		_backpackGrid.OffsetBottom = 402f;

		var botBar = new HBoxContainer();
		botBar.AddThemeConstantOverride("separation", 8);
		invRoot.AddChild(botBar);
		botBar.OffsetLeft = 308f;
		botBar.OffsetTop = 410f;
		botBar.OffsetRight = 766f;
		botBar.OffsetBottom = 438f;

		_btnFilterAll = CreateFilterBtn("BtnFilterAll", "Sort All", () => SetFilterTag(HiddenItemTag.None), false);
		_btnFilterConsumables = CreateFilterBtn("BtnFilterConsumables", "Consumables", () => SetFilterTag(HiddenItemTag.Consumable), false);
		_btnFilterMaterials = CreateFilterBtn("BtnFilterMaterials", "Materials", () => SetFilterTag(HiddenItemTag.Material), false);
		botBar.AddChild(_btnFilterAll);
		botBar.AddChild(_btnFilterConsumables);
		botBar.AddChild(_btnFilterMaterials);
		botBar.AddChild(new Control { SizeFlagsHorizontal = SizeFlags.ExpandFill });

		botBar.AddChild(CreateFilterBtn("BtnDiscardSelected", "Discard Selected", () =>
		{
			if (_selectedStack != null && _telemetry != null && _telemetry.Backpack.Contains(_selectedStack))
			{
				string dropped = _selectedStack.Name;
				if (_hoveredStack == _selectedStack) _hoveredStack = null;
				_telemetry.DropBackpackItem(_selectedStack);
				_selectedStack = null;
				StatusToastRequested?.Invoke($"Đã thả {dropped} xuống đất.");
			}
		}, true));
	}

	private void UpdateFilterButtonStyles()
	{
		if (_btnFilterAll == null) return;
		ApplyFilterStyle(_btnFilterAll, _activeFilterTag == HiddenItemTag.None);
		ApplyFilterStyle(_btnFilterConsumables, _activeFilterTag == HiddenItemTag.Consumable);
		ApplyFilterStyle(_btnFilterMaterials, _activeFilterTag == HiddenItemTag.Material);
	}

	private void ApplyFilterStyle(Button btn, bool active)
	{
		if (btn == null) return;
		btn.AddThemeStyleboxOverride("normal", active ? _filterActiveStyle : _filterInactiveStyle);
		btn.AddThemeStyleboxOverride("hover", _filterActiveStyle);
	}

	private void BuildFloatingTooltip()
	{
		_tooltipRoot = new Control
		{
			Name = "ItemTooltipPanel",
			Visible = false,
			MouseFilter = MouseFilterEnum.Ignore
		};
		AddChild(_tooltipRoot);
		_tooltipRoot.AnchorLeft = 0.5f;
		_tooltipRoot.AnchorRight = 0.5f;
		_tooltipRoot.AnchorTop = 0.5f;
		_tooltipRoot.AnchorBottom = 0.5f;
		_tooltipRoot.OffsetLeft = 272f;
		_tooltipRoot.OffsetRight = 518f;
		_tooltipRoot.OffsetTop = -136f;
		_tooltipRoot.OffsetBottom = 84f;

		var tipTex = new TextureRect
		{
			Texture = UiIconHelper.Load(TooltipFramePath),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.Scale,
			MouseFilter = MouseFilterEnum.Ignore
		};
		_tooltipRoot.AddChild(tipTex);
		tipTex.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		_tooltipIcon = new TextureRect
		{
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
			MouseFilter = MouseFilterEnum.Ignore
		};
		_tooltipRoot.AddChild(_tooltipIcon);
		_tooltipIcon.OffsetLeft = 14f;
		_tooltipIcon.OffsetTop = 12f;
		_tooltipIcon.OffsetRight = 49f;
		_tooltipIcon.OffsetBottom = 47f;

		_tooltipTitle = new Label { Text = "Item Name", ClipText = true, MouseFilter = MouseFilterEnum.Ignore };
		_tooltipTitle.AddThemeFontSizeOverride("font_size", 12);
		_tooltipTitle.AddThemeColorOverride("font_color", new Color(0.55f, 0.82f, 1f));
		_tooltipRoot.AddChild(_tooltipTitle);
		_tooltipTitle.OffsetLeft = 58f;
		_tooltipTitle.OffsetTop = 11f;
		_tooltipTitle.OffsetRight = 236f;
		_tooltipTitle.OffsetBottom = 30f;

		_tooltipSub = new Label { Text = "Rarity - Type", ClipText = true, MouseFilter = MouseFilterEnum.Ignore };
		_tooltipSub.AddThemeFontSizeOverride("font_size", 10);
		_tooltipSub.AddThemeColorOverride("font_color", new Color(0.45f, 0.68f, 0.90f));
		_tooltipRoot.AddChild(_tooltipSub);
		_tooltipSub.OffsetLeft = 58f;
		_tooltipSub.OffsetTop = 29f;
		_tooltipSub.OffsetRight = 236f;
		_tooltipSub.OffsetBottom = 47f;

		_tooltipDesc = new Label { Text = "Description", AutowrapMode = TextServer.AutowrapMode.WordSmart, MouseFilter = MouseFilterEnum.Ignore };
		_tooltipDesc.AddThemeFontSizeOverride("font_size", 10);
		_tooltipDesc.AddThemeColorOverride("font_color", new Color(0.88f, 0.91f, 0.96f));
		_tooltipRoot.AddChild(_tooltipDesc);
		_tooltipDesc.OffsetLeft = 12f;
		_tooltipDesc.OffsetTop = 60f;
		_tooltipDesc.OffsetRight = 234f;
		_tooltipDesc.OffsetBottom = 104f;

		_tooltipMeta = new Label { Text = "Cooldown / Rarity / Stack", AutowrapMode = TextServer.AutowrapMode.WordSmart, MouseFilter = MouseFilterEnum.Ignore };
		_tooltipMeta.AddThemeFontSizeOverride("font_size", 10);
		_tooltipMeta.AddThemeColorOverride("font_color", new Color(0.76f, 0.81f, 0.90f));
		_tooltipRoot.AddChild(_tooltipMeta);
		_tooltipMeta.OffsetLeft = 12f;
		_tooltipMeta.OffsetTop = 106f;
		_tooltipMeta.OffsetRight = 234f;
		_tooltipMeta.OffsetBottom = 164f;

		var hint = new Label
		{
			Text = "[LMB] Use / Equip  |  [1-6] Hotbar\n[RMB] Drop  |  [F] Quick Loot",
			AutowrapMode = TextServer.AutowrapMode.WordSmart,
			MouseFilter = MouseFilterEnum.Ignore
		};
		hint.AddThemeFontSizeOverride("font_size", 9);
		hint.AddThemeColorOverride("font_color", UiStyleFactory.GoldTextColor);
		_tooltipRoot.AddChild(hint);
		hint.OffsetLeft = 12f;
		hint.OffsetTop = 170f;
		hint.OffsetRight = 236f;
		hint.OffsetBottom = 210f;
	}

	private void RefreshGroundList()
	{
		if (_groundListBox == null || _telemetry == null) return;
		foreach (Node child in _groundListBox.GetChildren())
		{
			_groundListBox.RemoveChild(child);
			child.QueueFree();
		}

		if (_groundHeaderLbl != null)
		{
			_groundHeaderLbl.Text = !string.IsNullOrWhiteSpace(_telemetry.NearbyContainerTitle) && _telemetry.GroundLoot.Count > 0
				? $"{_telemetry.NearbyContainerTitle} ({_telemetry.GroundLoot.Count})"
				: $"GROUND / NEARBY ({_telemetry.GroundLoot.Count} Items)";
		}

		for (int i = 0; i < _telemetry.GroundLoot.Count; i++)
		{
			int idx = i;
			MatchItemStack item = _telemetry.GroundLoot[i];

			var btn = new Button
			{
				Name = $"GroundLootBtn_{i}",
				CustomMinimumSize = new Vector2(154f, 40f),
				FocusMode = FocusModeEnum.None,
				MouseDefaultCursorShape = CursorShape.PointingHand
			};
			btn.AddThemeStyleboxOverride("normal", _groundRowStyle);
			btn.AddThemeStyleboxOverride("hover", _groundRowStyle);
			btn.MouseEntered += () =>
			{
				_hoveredStack = item;
				RefreshTooltip();
			};
			btn.MouseExited += () =>
			{
				if (_hoveredStack == item)
				{
					_hoveredStack = null;
					RefreshTooltip();
				}
			};
			btn.Pressed += () =>
			{
				if (_hoveredStack == item) _hoveredStack = null;
				if (_telemetry.TryLootGroundItem(idx, out string msg)) StatusToastRequested?.Invoke(msg);
			};
			_groundListBox.AddChild(btn);

			var ic = new TextureRect
			{
				Texture = UiIconHelper.Load(item.IconPath),
				ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
				StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
				MouseFilter = MouseFilterEnum.Ignore
			};
			btn.AddChild(ic);
			ic.OffsetLeft = 5f;
			ic.OffsetTop = 5f;
			ic.OffsetRight = 35f;
			ic.OffsetBottom = 35f;

			var lbl = new Label
			{
				Text = $"{item.Name} x{item.Quantity}",
				VerticalAlignment = VerticalAlignment.Center,
				ClipText = true,
				MouseFilter = MouseFilterEnum.Ignore
			};
			lbl.AddThemeFontSizeOverride("font_size", 10);
			lbl.AddThemeColorOverride("font_color", UiStyleFactory.GetRarityColor(item.Rarity));
			btn.AddChild(lbl);
			lbl.OffsetLeft = 40f;
			lbl.OffsetTop = 4f;
			lbl.OffsetRight = 128f;
			lbl.OffsetBottom = 36f;
		}
	}

	private void RefreshBackpackGrid()
	{
		if (_backpackGrid == null || _telemetry == null) return;
		foreach (Node child in _backpackGrid.GetChildren())
		{
			_backpackGrid.RemoveChild(child);
			child.QueueFree();
		}

		List<MatchItemStack> visibleItems = _telemetry.Backpack
			.Where(item => item.MatchesFilterTag(_activeFilterTag))
			.ToList();

		if (_backpackHeaderLbl != null)
		{
			string filterLabel = _activeFilterTag switch
			{
				HiddenItemTag.Consumable => " — CONSUMABLES",
				HiddenItemTag.Material => " — MATERIALS",
				_ => string.Empty
			};
			_backpackHeaderLbl.Text = $"BACKPACK ({_telemetry.Backpack.Count:00}/{MatchTelemetryState.TotalBackpackSlots} Slots){filterLabel}";
		}

		if (_selectedStack != null && !visibleItems.Contains(_selectedStack))
			_selectedStack = null;

		Texture2D lockedTex = UiIconHelper.Load(SlotLockedPath);

		for (int i = 0; i < 24; i++)
		{
			if (i >= MatchTelemetryState.UnlockedBackpackSlots)
			{
				var lockRect = new TextureRect
				{
					Texture = lockedTex,
					ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
					StretchMode = TextureRect.StretchModeEnum.Scale,
					CustomMinimumSize = new Vector2(68f, 68f)
				};
				_backpackGrid.AddChild(lockRect);
				continue;
			}

			if (i < visibleItems.Count)
			{
				MatchItemStack stack = visibleItems[i];
				bool isSel = stack == _selectedStack;

				var btn = new Button
				{
					Name = $"BackpackSlot_{i}",
					CustomMinimumSize = new Vector2(68f, 68f),
					FocusMode = FocusModeEnum.None,
					MouseDefaultCursorShape = CursorShape.PointingHand
				};
				btn.AddThemeStyleboxOverride("normal", _backpackSlotStyle);
				btn.AddThemeStyleboxOverride("hover", _backpackSlotStyle);
				_backpackGrid.AddChild(btn);

				if (isSel)
				{
					var selBorder = new Panel { MouseFilter = MouseFilterEnum.Ignore };
					selBorder.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(Colors.Transparent, UiStyleFactory.GoldTextColor, 2, 4));
					btn.AddChild(selBorder);
					selBorder.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
				}

				var ic = new TextureRect
				{
					Texture = UiIconHelper.Load(stack.IconPath),
					ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
					StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
					MouseFilter = MouseFilterEnum.Ignore
				};
				btn.AddChild(ic);
				ic.OffsetLeft = 10f;
				ic.OffsetTop = 8f;
				ic.OffsetRight = 58f;
				ic.OffsetBottom = 54f;

				var qty = new Label
				{
					Text = $"x{stack.Quantity}",
					HorizontalAlignment = HorizontalAlignment.Right,
					MouseFilter = MouseFilterEnum.Ignore
				};
				qty.AddThemeFontSizeOverride("font_size", 10);
				qty.AddThemeColorOverride("font_color", Colors.White);
				btn.AddChild(qty);
				qty.OffsetLeft = 20f;
				qty.OffsetTop = 48f;
				qty.OffsetRight = 62f;
				qty.OffsetBottom = 65f;

				btn.MouseEntered += () =>
				{
					_hoveredStack = stack;
					RefreshTooltip();
				};
				btn.MouseExited += () =>
				{
					if (_hoveredStack == stack)
					{
						_hoveredStack = null;
						RefreshTooltip();
					}
				};
				btn.GuiInput += ev =>
				{
					if (ev is not InputEventMouseButton mb || !mb.Pressed) return;
					_selectedStack = stack;
					if (mb.ButtonIndex == MouseButton.Left)
					{
						if (_telemetry.TryUseBackpackItem(stack, -1, out string msg))
							StatusToastRequested?.Invoke(msg);
					}
					else if (mb.ButtonIndex == MouseButton.Right)
					{
						if (_hoveredStack == stack) _hoveredStack = null;
						_telemetry.DropBackpackItem(stack);
						StatusToastRequested?.Invoke($"Đã thả {stack.Name} xuống đất.");
					}
				};
			}
			else
			{
				var emptySlot = new TextureRect
				{
					Texture = UiIconHelper.Load(SlotBackpackPath),
					ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
					StretchMode = TextureRect.StretchModeEnum.Scale,
					CustomMinimumSize = new Vector2(68f, 68f)
				};
				_backpackGrid.AddChild(emptySlot);
			}
		}
	}

	private void RefreshTooltip()
	{
		if (_tooltipRoot == null) return;
		if (_hoveredStack == null)
		{
			_tooltipRoot.Visible = false;
			return;
		}

		_tooltipRoot.Visible = true;
		_tooltipIcon.Texture = UiIconHelper.Load(_hoveredStack.IconPath);
		_tooltipTitle.Text = _hoveredStack.Name;
		_tooltipTitle.AddThemeColorOverride("font_color", UiStyleFactory.GetRarityColor(_hoveredStack.Rarity));
		_tooltipSub.Text = $"{_hoveredStack.Rarity} - {_hoveredStack.TypeLabel}";
		_tooltipDesc.Text = _hoveredStack.Description;
		string cdStr = _hoveredStack.CooldownSeconds > 0f ? $"{_hoveredStack.CooldownSeconds:F0} seconds" : "Passive / Gear";
		_tooltipMeta.Text = $"Cooldown: {cdStr}\nRarity: {_hoveredStack.Rarity}\nQuantity / Stack: {_hoveredStack.Quantity}";
	}

	private void AddGearSlot(Control parent, string gearKey, string slotTexPath, float x, float y, float w, float h)
	{
		Texture2D silhouetteTex = UiIconHelper.Load(slotTexPath);

		var box = new TextureRect
		{
			Name = $"GearSlot_{gearKey}",
			Texture = silhouetteTex,
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.Scale
		};
		parent.AddChild(box);
		box.OffsetLeft = x;
		box.OffsetTop = y;
		box.OffsetRight = x + w;
		box.OffsetBottom = y + h;

		var equippedIcon = new TextureRect
		{
			Name = $"GearEquippedIcon_{gearKey}",
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
			Visible = false,
			MouseFilter = MouseFilterEnum.Ignore
		};
		box.AddChild(equippedIcon);
		equippedIcon.OffsetLeft = 6f;
		equippedIcon.OffsetTop = 6f;
		equippedIcon.OffsetRight = w - 6f;
		equippedIcon.OffsetBottom = h - 6f;

		var hitBtn = new Button
		{
			Name = $"GearSlotBtn_{gearKey}",
			Flat = true,
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = CursorShape.PointingHand
		};
		box.AddChild(hitBtn);
		hitBtn.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		hitBtn.MouseEntered += () =>
		{
			if (_telemetry != null && _telemetry.EquippedGear.TryGetValue(gearKey, out MatchItemStack eq) && eq != null)
			{
				_hoveredStack = eq;
				RefreshTooltip();
			}
		};
		hitBtn.MouseExited += () =>
		{
			if (_telemetry != null && _telemetry.EquippedGear.TryGetValue(gearKey, out MatchItemStack eq) && _hoveredStack == eq)
			{
				_hoveredStack = null;
				RefreshTooltip();
			}
		};
		hitBtn.GuiInput += ev =>
		{
			if (ev is InputEventMouseButton mb && mb.Pressed &&
				(mb.ButtonIndex == MouseButton.Right || mb.ButtonIndex == MouseButton.Left))
			{
				if (_telemetry != null)
				{
					bool unequipped = _telemetry.TryUnequipGearSlot(gearKey, out string msg);
					if (unequipped)
					{
						_hoveredStack = null;
						RefreshTooltip();
					}
					if (!string.IsNullOrEmpty(msg))
						StatusToastRequested?.Invoke(msg);
				}
			}
		};

		_gearSlots[gearKey] = new GearSlotView
		{
			BgRect = box,
			EmptySilhouetteTex = silhouetteTex,
			EquippedIconRect = equippedIcon,
			HitButton = hitBtn
		};
	}

	private static void AddSmallCaption(Control parent, string text, float x, float y)
	{
		var l = new Label { Text = text };
		l.AddThemeFontSizeOverride("font_size", 10);
		l.AddThemeColorOverride("font_color", new Color(0.80f, 0.85f, 0.93f));
		parent.AddChild(l);
		l.OffsetLeft = x;
		l.OffsetTop = y;
		l.OffsetRight = x + 64f;
		l.OffsetBottom = y + 15f;
	}

	private static Label CreateBottomStatBox(HBoxContainer parent, string text, Color col)
	{
		var p = new PanelContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		p.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(new Color(0.09f, 0.12f, 0.18f, 0.95f), new Color(0.28f, 0.34f, 0.46f, 0.75f), 1, 4, 4, 3));
		var l = new Label { Text = text, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
		l.AddThemeFontSizeOverride("font_size", 10);
		l.AddThemeColorOverride("font_color", col);
		p.AddChild(l);
		parent.AddChild(p);
		return l;
	}

	private Button CreateFilterBtn(string nodeName, string text, Action onClick, bool isDanger)
	{
		var btn = new Button
		{
			Name = nodeName,
			Text = text,
			CustomMinimumSize = new Vector2(isDanger ? 116f : 86f, 26f),
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = CursorShape.PointingHand
		};
		btn.AddThemeFontSizeOverride("font_size", 10);
		btn.AddThemeColorOverride("font_color", isDanger ? new Color(1f, 0.88f, 0.88f) : new Color(0.90f, 0.93f, 0.98f));

		if (isDanger)
		{
			Color bg = new(0.46f, 0.16f, 0.16f, 0.95f);
			Color bd = new(0.76f, 0.32f, 0.32f, 0.9f);
			btn.AddThemeStyleboxOverride("normal", UiStyleFactory.CreateFlatBox(bg, bd, 1, 5, 8, 3));
			btn.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(bg.Lightened(0.15f), UiStyleFactory.GoldTextColor, 1, 5, 8, 3));
		}
		else
		{
			btn.AddThemeStyleboxOverride("normal", _filterInactiveStyle);
			btn.AddThemeStyleboxOverride("hover", _filterActiveStyle);
		}
		btn.Pressed += onClick;
		return btn;
	}

	private static Node3D BuildMiniMageModel()
	{
		var root = new Node3D();
		var robeMat = new StandardMaterial3D { AlbedoColor = new Color(0.14f, 0.34f, 0.72f), Roughness = 0.55f };
		var goldMat = new StandardMaterial3D { AlbedoColor = new Color(0.95f, 0.78f, 0.22f), Metallic = 0.7f, Roughness = 0.3f };
		var skinMat = new StandardMaterial3D { AlbedoColor = new Color(0.96f, 0.80f, 0.66f), Roughness = 0.65f };
		var woodMat = new StandardMaterial3D { AlbedoColor = new Color(0.36f, 0.22f, 0.12f), Roughness = 0.8f };
		var crysMat = new StandardMaterial3D
		{
			AlbedoColor = new Color(0.3f, 0.95f, 1f),
			EmissionEnabled = true,
			Emission = new Color(0.2f, 0.9f, 1f),
			EmissionEnergyMultiplier = 2.5f
		};

		root.AddChild(new MeshInstance3D { Mesh = new CylinderMesh { TopRadius = 0.28f, BottomRadius = 0.55f, Height = 1.25f }, MaterialOverride = robeMat, Position = new Vector3(0f, 0.65f, 0f) });
		root.AddChild(new MeshInstance3D { Mesh = new CylinderMesh { TopRadius = 0.38f, BottomRadius = 0.40f, Height = 0.12f }, MaterialOverride = goldMat, Position = new Vector3(0f, 0.78f, 0f) });
		root.AddChild(new MeshInstance3D { Mesh = new SphereMesh { Radius = 0.28f, Height = 0.56f }, MaterialOverride = skinMat, Position = new Vector3(0f, 1.48f, 0f) });
		root.AddChild(new MeshInstance3D { Mesh = new CylinderMesh { TopRadius = 0.55f, BottomRadius = 0.58f, Height = 0.07f }, MaterialOverride = robeMat, Position = new Vector3(0f, 1.72f, 0f) });
		root.AddChild(new MeshInstance3D { Mesh = new CylinderMesh { TopRadius = 0.03f, BottomRadius = 0.34f, Height = 0.68f }, MaterialOverride = robeMat, Position = new Vector3(0f, 2.08f, 0f) });

		var staff = new Node3D { Position = new Vector3(0.54f, 0.95f, 0.22f), RotationDegrees = new Vector3(10f, 0f, -8f) };
		root.AddChild(staff);
		staff.AddChild(new MeshInstance3D { Mesh = new CylinderMesh { TopRadius = 0.045f, BottomRadius = 0.055f, Height = 1.9f }, MaterialOverride = woodMat });
		staff.AddChild(new MeshInstance3D { Mesh = new SphereMesh { Radius = 0.15f, Height = 0.3f }, MaterialOverride = crysMat, Position = new Vector3(0f, 1.05f, 0f) });
		return root;
	}
}
