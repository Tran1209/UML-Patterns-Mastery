using System;
using System.Collections.Generic;
using Godot;
using Godot3DArena.Core.Hybrid;
using Godot3DArena.Gameplay.Hybrid;

namespace Godot3DArena.UI;

/// <summary>
/// Giao dien Zero-Stop dong bo tu SurvivalHeroes3D-main gan gon vao ArenaHud (khong che Dragon Action Bar):
/// - Bottom-Left (2x2): 4 O Trang Bi [F1-F4] (Mua Phoi +400G / Nang 1 cham / Re nhanh goi y 30s / Chuot phai chuyen nhanh)
/// - Top-Right (duoi thanh tien ich): Kill Feed + Bang Hom Xac / Ruong / Hom Thinh Do (chong rua do Swap Laundering)
/// - Bottom-Right: 3 nut test nhanh (+1000G, Thinh Do, Hom Xac) de doi ngu kiem thu ngay.
/// </summary>
public partial class HybridZeroStopOverlay : Control
{
	private static readonly string[] SlotOrder = HybridItemDatabase.SlotOrder;
	private static readonly string[] SlotKeys = { "F1", "F2", "F3", "F4" };
	private const float DebounceSec = 0.25f;
	private const float HoldThresholdSec = 0.40f;

	private HybridMatchDirector _director;
	private HybridInventory _inv;
	private HybridLootContainer3D _activeContainer;

	private readonly Dictionary<string, EquipCardView> _cards = new(StringComparer.OrdinalIgnoreCase);
	private readonly Dictionary<string, float> _debounce = new(StringComparer.OrdinalIgnoreCase)
	{
		["WEAPON"] = 0f, ["ARMOR"] = 0f, ["BOOTS"] = 0f, ["ACCESSORY"] = 0f
	};

	private Control _branchBarHolder;
	private HBoxContainer _branchCardsHbox;
	private string _openBranchCategory = string.Empty;
	private readonly List<string> _openBranchTargets = new();

	private PanelContainer _detailTooltip;
	private RichTextLabel _detailRich;
	private VBoxContainer _detailSwitchBox;
	private string _openDetailCategory = string.Empty;

	private VBoxContainer _killFeedBox;
	private PanelContainer _lootPanel;
	private Label _lootTitleLbl;
	private Button _btnQuickSalvage;
	private VBoxContainer _lootRowsBox;
	private AudioStreamPlayer _forgeSfx;

	public bool IsBranchPopupOpen => _branchBarHolder != null && _branchBarHolder.Visible;

	private enum CardState { EmptyLocked, EmptyBuyable, EquippedIdle, ReadyStraight, ReadyBranch }

	private sealed partial class EquipCardView : Control
	{
		public event Action<string> ShortTapped;
		public event Action<string> HoldTriggered;

		public string Category = "WEAPON";
		public string SlotLabel = "VŨ KHÍ";
		public string HotkeyLabel = "F1";
		public CardState State = CardState.EmptyLocked;
		public int Tier;
		public string ItemTitle = string.Empty;
		public int CostValue = 400;

		private float _pulseT;
		private float _flashAlpha;
		private bool _pressing;
		private bool _holdFired;
		private float _holdElapsed;

		public override void _Ready()
		{
			CustomMinimumSize = new Vector2(106f, 62f);
			MouseFilter = MouseFilterEnum.Stop;
			MouseDefaultCursorShape = CursorShape.PointingHand;
		}

		public void TriggerFlash()
		{
			_flashAlpha = 1.0f;
			QueueRedraw();
		}

		public override void _Process(double delta)
		{
			float dt = (float)delta;
			bool redraw = false;
			if (State is CardState.ReadyStraight or CardState.ReadyBranch or CardState.EmptyBuyable)
			{
				_pulseT += dt * 5.2f;
				redraw = true;
			}
			if (_flashAlpha > 0f)
			{
				_flashAlpha = MathF.Max(0f, _flashAlpha - dt * 3.0f);
				redraw = true;
			}
			if (_pressing && !_holdFired)
			{
				_holdElapsed += dt;
				if (_holdElapsed >= HoldThresholdSec)
				{
					_holdFired = true;
					if (Tier > 0) HoldTriggered?.Invoke(Category);
				}
			}
			if (redraw) QueueRedraw();
		}

		public override void _GuiInput(InputEvent @event)
		{
			if (@event is InputEventMouseButton mb)
			{
				if (mb.ButtonIndex == MouseButton.Right && mb.Pressed)
				{
					if (Tier > 0) HoldTriggered?.Invoke(Category);
					AcceptEvent();
				}
				else if (mb.ButtonIndex == MouseButton.Left)
				{
					if (mb.Pressed)
					{
						_pressing = true;
						_holdFired = false;
						_holdElapsed = 0f;
					}
					else
					{
						if (_pressing && !_holdFired) ShortTapped?.Invoke(Category);
						_pressing = false;
					}
					AcceptEvent();
				}
			}
		}

		public override void _Draw()
		{
			Rect2 r = new(Vector2.Zero, Size);
			float pulse = 0.5f + 0.5f * Mathf.Sin(_pulseT);
			Font font = ThemeDB.FallbackFont;

			Color bg = State switch
			{
				CardState.ReadyStraight => new Color(0.08f, 0.19f, 0.16f, 0.94f),
				CardState.ReadyBranch => new Color(0.20f, 0.16f, 0.08f, 0.94f),
				_ => new Color(0.07f, 0.10f, 0.16f, 0.90f)
			};
			DrawRect(r, bg, true);

			if (State is CardState.EmptyLocked or CardState.EmptyBuyable)
			{
				Color dashCol = State == CardState.EmptyLocked
					? new Color(0.32f, 0.38f, 0.48f, 0.55f)
					: new Color(0.96f, 0.84f, 0.35f, 0.65f + 0.30f * pulse);
				DrawRect(r.Grow(-1.5f), dashCol, false, 1.8f);
			}
			else if (State == CardState.EquippedIdle)
			{
				DrawRect(r.Grow(-1f), HybridItemDatabase.GetTierColor(Tier), false, 2.0f);
			}
			else if (State == CardState.ReadyStraight)
			{
				Color g = new(0.24f, 0.98f, 0.54f, 0.65f + 0.35f * pulse);
				DrawRect(r.Grow(-1.5f), g, false, 2.6f);
				float cx = Size.X - 12f;
				float cy = 11f - pulse * 2f;
				DrawColoredPolygon(new[] { new Vector2(cx, cy - 5), new Vector2(cx - 5, cy + 4), new Vector2(cx + 5, cy + 4) }, g);
			}
			else if (State == CardState.ReadyBranch)
			{
				Color y = new(1.0f, 0.80f, 0.20f, 0.68f + 0.32f * pulse);
				DrawRect(r.Grow(-1.5f), y, false, 2.6f);
				float fx = Size.X - 12f;
				float fy = 12f;
				DrawLine(new Vector2(fx, fy + 4), new Vector2(fx, fy), y, 2f);
				DrawLine(new Vector2(fx, fy), new Vector2(fx - 5, fy - 5), y, 2f);
				DrawLine(new Vector2(fx, fy), new Vector2(fx + 5, fy - 5), y, 2f);
			}

			DrawString(font, new Vector2(6f, 13f), $"[{HotkeyLabel}] {SlotLabel}", HorizontalAlignment.Left, Size.X - 20f, 9, new Color(0.68f, 0.78f, 0.90f));

			if (State == CardState.EmptyLocked)
			{
				DrawString(font, new Vector2(0f, 38f), "Trống (400G)", HorizontalAlignment.Center, Size.X, 10, new Color(0.48f, 0.55f, 0.65f));
			}
			else if (State == CardState.EmptyBuyable)
			{
				Color buyCol = new(0.98f, 0.88f, 0.42f, 0.80f + 0.20f * pulse);
				DrawString(font, new Vector2(0f, 35f), $"+ {CostValue}G", HorizontalAlignment.Center, Size.X, 13, buyCol);
				DrawString(font, new Vector2(0f, 52f), "Mua Phôi", HorizontalAlignment.Center, Size.X, 9, new Color(0.78f, 0.86f, 0.94f));
			}
			else
			{
				Color nCol = HybridItemDatabase.GetTierColor(Tier).Lightened(0.24f);
				DrawString(font, new Vector2(4f, 34f), ItemTitle, HorizontalAlignment.Center, Size.X - 8f, 10, nCol);
				if (State == CardState.ReadyStraight)
					DrawString(font, new Vector2(4f, 52f), $"▲ Nâng • {CostValue}G", HorizontalAlignment.Center, Size.X - 8f, 9, new Color(0.36f, 0.98f, 0.62f));
				else if (State == CardState.ReadyBranch)
					DrawString(font, new Vector2(4f, 52f), $"Nhánh • {CostValue}G", HorizontalAlignment.Center, Size.X - 8f, 9, new Color(1.0f, 0.84f, 0.30f));
				else
					DrawString(font, new Vector2(4f, 52f), Tier < 5 ? $"T{Tier} • Chuột phải" : "★ TỐI THƯỢNG", HorizontalAlignment.Center, Size.X - 8f, 9, new Color(0.58f, 0.66f, 0.76f));
			}

			if (_flashAlpha > 0.01f)
				DrawRect(r, new Color(1.0f, 0.95f, 0.72f, _flashAlpha * 0.65f), true);
		}
	}

	public override void _Ready()
	{
		Name = "HybridZeroStopOverlay";
		SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
		MouseFilter = MouseFilterEnum.Ignore;
		SetupForgeSfx();
		BuildUi();
	}

	public void BindDirector(HybridMatchDirector director)
	{
		UnbindDirector();
		_director = director;
		if (_director == null) return;

		_director.ActiveContainerChanged += OnActiveContainerChanged;
		_director.KillFeedPushed += PushKillFeed;
		BindInventory(_director.Inventory);
		OnActiveContainerChanged(_director.ActiveContainer);
	}

	public void BindInventory(HybridInventory inv)
	{
		if (_inv != null)
		{
			_inv.GoldChanged -= OnGoldChanged;
			_inv.EquipmentChanged -= OnEquipmentChanged;
			_inv.SlotUpgraded -= OnSlotUpgraded;
		}
		_inv = inv;
		if (_inv != null)
		{
			_inv.GoldChanged += OnGoldChanged;
			_inv.EquipmentChanged += OnEquipmentChanged;
			_inv.SlotUpgraded += OnSlotUpgraded;
			RefreshEquipmentVisuals();
			RefreshLootPopup();
		}
	}

	public override void _ExitTree()
	{
		UnbindDirector();
	}

	private void UnbindDirector()
	{
		if (_director != null)
		{
			_director.ActiveContainerChanged -= OnActiveContainerChanged;
			_director.KillFeedPushed -= PushKillFeed;
		}
		if (_inv != null)
		{
			_inv.GoldChanged -= OnGoldChanged;
			_inv.EquipmentChanged -= OnEquipmentChanged;
			_inv.SlotUpgraded -= OnSlotUpgraded;
		}
		if (_activeContainer != null && IsInstanceValid(_activeContainer))
			_activeContainer.LootChanged -= OnContainerLootChanged;
	}

	public override void _Process(double delta)
	{
		float dt = (float)delta;
		foreach (string cat in SlotOrder)
		{
			if (_debounce[cat] > 0f) _debounce[cat] = MathF.Max(0f, _debounce[cat] - dt);
		}
	}

	public override void _Input(InputEvent @event)
	{
		if (_inv == null || @event is not InputEventKey ke || !ke.Pressed || ke.Echo) return;
		if (GetViewport()?.GuiGetFocusOwner() is LineEdit or TextEdit) return;

		Key k = ke.Keycode != Key.None ? ke.Keycode : ke.PhysicalKeycode;

		// Khi The Re Nhanh dang mo -> phim 1/2/3/4 chot nhanh ngay
		if (_branchBarHolder != null && _branchBarHolder.Visible)
		{
			int idx = k switch
			{
				Key.Key1 => 0,
				Key.Key2 => 1,
				Key.Key3 => 2,
				Key.Key4 => 3,
				_ => -1
			};
			if (idx >= 0 && idx < _openBranchTargets.Count)
			{
				CommitBranchChoice(_openBranchCategory, _openBranchTargets[idx]);
				GetViewport().SetInputAsHandled();
				return;
			}
			if (k == Key.Escape)
			{
				CloseUpgradePopups();
				GetViewport().SetInputAsHandled();
				return;
			}
		}

		// Phim tat F1-F4 nang cap / mua Phoi / mo The Re Nhanh Zero-Stop
		int slotIdx = k switch
		{
			Key.F1 => 0,
			Key.F2 => 1,
			Key.F3 => 2,
			Key.F4 => 3,
			_ => -1
		};
		if (slotIdx >= 0)
		{
			OnSlotShortTapped(SlotOrder[slotIdx]);
			GetViewport().SetInputAsHandled();
			return;
		}

		if (k is Key.Q or Key.E or Key.R)
			CloseUpgradePopups();
	}

	public void CloseUpgradePopups()
	{
		if (_branchBarHolder != null) _branchBarHolder.Visible = false;
		if (_detailTooltip != null) _detailTooltip.Visible = false;
	}

	public void PushKillFeed(string killer, string victim, string weaponLabel)
	{
		if (_killFeedBox == null || !IsInstanceValid(_killFeedBox)) return;
		while (_killFeedBox.GetChildCount() >= 4)
			_killFeedBox.GetChild(0).QueueFree();

		var chip = new PanelContainer { MouseFilter = MouseFilterEnum.Ignore };
		chip.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(new Color(0.08f, 0.11f, 0.18f, 0.88f), new Color(0.95f, 0.42f, 0.32f), 1, 6, 8, 4));
		var lbl = new Label { Text = $"⚔ {killer}  ➜  {victim}  [{weaponLabel}]" };
		lbl.AddThemeFontSizeOverride("font_size", 11);
		chip.AddChild(lbl);
		_killFeedBox.AddChild(chip);

		Tween tw = chip.CreateTween();
		tw.TweenInterval(3.5);
		tw.TweenProperty(chip, "modulate:a", 0.0f, 0.6);
		tw.TweenCallback(Callable.From(chip.QueueFree));
	}

	private void OnGoldChanged(int _)
	{
		RefreshEquipmentVisuals();
		if (_branchBarHolder != null && _branchBarHolder.Visible && !string.IsNullOrEmpty(_openBranchCategory))
			OpenBranchCards(_openBranchCategory);
		if (_detailTooltip != null && _detailTooltip.Visible && !string.IsNullOrEmpty(_openDetailCategory))
			OpenDetailTooltip(_openDetailCategory);
	}

	private void OnEquipmentChanged()
	{
		RefreshEquipmentVisuals();
		RefreshLootPopup();
	}

	private void OnSlotUpgraded(string category, string _, bool __)
	{
		_debounce[category] = DebounceSec;
		if (_cards.TryGetValue(category, out EquipCardView card) && IsInstanceValid(card))
			card.TriggerFlash();
		PlayForgeChime();
	}

	private void RefreshEquipmentVisuals()
	{
		if (_inv == null) return;
		foreach (string cat in SlotOrder)
		{
			if (!_cards.TryGetValue(cat, out EquipCardView card)) continue;
			HybridItemInstance inst = _inv.Equipped[cat];
			if (inst == null)
			{
				card.Tier = 0;
				card.ItemTitle = string.Empty;
				card.CostValue = 400;
				card.State = _inv.Gold >= 400 ? CardState.EmptyBuyable : CardState.EmptyLocked;
			}
			else
			{
				HybridItemDefinition d = inst.GetData();
				card.Tier = d?.Tier ?? 1;
				card.ItemTitle = d?.Name ?? "?";
				int cost = d?.UpgradeCost ?? 0;
				card.CostValue = cost;
				int nextCount = d?.NextTierIds?.Count ?? 0;
				if (nextCount == 0 || cost <= 0 || _inv.Gold < cost)
					card.State = CardState.EquippedIdle;
				else if (nextCount == 1)
					card.State = CardState.ReadyStraight;
				else
					card.State = CardState.ReadyBranch;
			}
			card.QueueRedraw();
		}
	}

	private void OnSlotShortTapped(string category)
	{
		if (_inv == null || _debounce[category] > 0f) return;
		if (_detailTooltip != null) _detailTooltip.Visible = false;

		HybridItemInstance inst = _inv.Equipped[category];
		if (inst == null)
		{
			if (_inv.Gold >= 400)
			{
				if (_branchBarHolder != null) _branchBarHolder.Visible = false;
				_inv.BuyBaseItem(category);
			}
			return;
		}

		HybridItemDefinition d = inst.GetData();
		if (d == null || d.NextTierIds.Count == 0 || d.UpgradeCost <= 0 || _inv.Gold < d.UpgradeCost)
		{
			if (_branchBarHolder != null) _branchBarHolder.Visible = false;
			return;
		}

		if (d.NextTierIds.Count == 1)
		{
			if (_branchBarHolder != null) _branchBarHolder.Visible = false;
			_inv.UpgradeSlot(category, d.NextTierIds[0]);
		}
		else
		{
			if (_branchBarHolder != null && _branchBarHolder.Visible && _openBranchCategory == category)
				_branchBarHolder.Visible = false;
			else
				OpenBranchCards(category);
		}
	}

	private void OpenBranchCards(string category)
	{
		if (_inv == null || _branchBarHolder == null) return;
		HybridItemInstance inst = _inv.Equipped[category];
		HybridItemDefinition d = inst?.GetData();
		if (d == null || d.NextTierIds.Count < 2 || _inv.Gold < d.UpgradeCost)
		{
			_branchBarHolder.Visible = false;
			return;
		}

		if (_detailTooltip != null) _detailTooltip.Visible = false;
		_openBranchCategory = category;
		_openBranchTargets.Clear();
		foreach (Node ch in _branchCardsHbox.GetChildren()) ch.QueueFree();

		string suggestedId = _inv.PickSuggestedBranch(d.NextTierIds);
		for (int i = 0; i < d.NextTierIds.Count; i++)
		{
			string nid = d.NextTierIds[i];
			_openBranchTargets.Add(nid);
			HybridItemDefinition nd = HybridItemDatabase.Instance.GetItem(nid);
			ShortTagInfo tagInfo = HybridItemDatabase.Instance.GetShortTagInfo(nid);
			bool isSug = string.Equals(nid, suggestedId, StringComparison.OrdinalIgnoreCase);

			var cardBtn = new Button
			{
				CustomMinimumSize = new Vector2(142f, 76f),
				FocusMode = FocusModeEnum.None,
				MouseDefaultCursorShape = CursorShape.PointingHand
			};
			Color borderCol = isSug ? new Color(0.28f, 0.96f, 0.56f) : tagInfo.Color;
			cardBtn.AddThemeStyleboxOverride("normal", UiStyleFactory.CreateFlatBox(new Color(0.07f, 0.10f, 0.17f, 0.96f), borderCol, 2, 8, 6, 4));
			cardBtn.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(new Color(0.12f, 0.17f, 0.28f, 0.98f), borderCol.Lightened(0.2f), 2, 8, 6, 4));
			string nidCopy = nid;
			cardBtn.Pressed += () => CommitBranchChoice(category, nidCopy);

			var vb = new VBoxContainer { Alignment = BoxContainer.AlignmentMode.Center, MouseFilter = MouseFilterEnum.Ignore };
			vb.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
			vb.OffsetLeft = 6f; vb.OffsetRight = -6f; vb.OffsetTop = 4f; vb.OffsetBottom = -4f;
			vb.AddThemeConstantOverride("separation", 1);
			cardBtn.AddChild(vb);

			var topRow = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
			vb.AddChild(topRow);
			var keyL = new Label { Text = $"[{i + 1}]", MouseFilter = MouseFilterEnum.Ignore };
			keyL.AddThemeFontSizeOverride("font_size", 9);
			keyL.AddThemeColorOverride("font_color", new Color(0.70f, 0.78f, 0.90f));
			topRow.AddChild(keyL);

			if (isSug)
			{
				var sugL = new Label { Text = "★ Gợi ý", SizeFlagsHorizontal = SizeFlags.ExpandFill, HorizontalAlignment = HorizontalAlignment.Right, MouseFilter = MouseFilterEnum.Ignore };
				sugL.AddThemeFontSizeOverride("font_size", 9);
				sugL.AddThemeColorOverride("font_color", new Color(0.32f, 0.98f, 0.58f));
				topRow.AddChild(sugL);
			}

			var nameL = new Label { Text = nd?.Name ?? "?", HorizontalAlignment = HorizontalAlignment.Center, ClipText = true, MouseFilter = MouseFilterEnum.Ignore };
			nameL.AddThemeFontSizeOverride("font_size", 11);
			vb.AddChild(nameL);

			var kwL = new Label { Text = tagInfo.Tag, HorizontalAlignment = HorizontalAlignment.Center, MouseFilter = MouseFilterEnum.Ignore };
			kwL.AddThemeFontSizeOverride("font_size", 10);
			kwL.AddThemeColorOverride("font_color", tagInfo.Color);
			vb.AddChild(kwL);

			var costL = new Label { Text = $"{d.UpgradeCost} Vàng", HorizontalAlignment = HorizontalAlignment.Center, MouseFilter = MouseFilterEnum.Ignore };
			costL.AddThemeFontSizeOverride("font_size", 10);
			costL.AddThemeColorOverride("font_color", new Color(1.0f, 0.84f, 0.28f));
			vb.AddChild(costL);

			_branchCardsHbox.AddChild(cardBtn);
		}
		_branchBarHolder.Visible = true;
	}

	private void CommitBranchChoice(string category, string targetId)
	{
		if (_inv == null || _debounce[category] > 0f) return;
		if (_inv.UpgradeSlot(category, targetId) && _branchBarHolder != null)
			_branchBarHolder.Visible = false;
	}

	private void OnSlotHoldTriggered(string category)
	{
		if (_detailTooltip != null && _detailTooltip.Visible && _openDetailCategory == category)
			_detailTooltip.Visible = false;
		else
			OpenDetailTooltip(category);
	}

	private void OpenDetailTooltip(string category)
	{
		if (_inv == null || _detailTooltip == null) return;
		HybridItemInstance inst = _inv.Equipped[category];
		HybridItemDefinition d = inst?.GetData();
		if (d == null)
		{
			_detailTooltip.Visible = false;
			return;
		}

		if (_branchBarHolder != null) _branchBarHolder.Visible = false;
		_openDetailCategory = category;

		string pDesc = HybridItemDatabase.GetPassiveDescription(d.PassiveId);
		string pLine = string.IsNullOrEmpty(pDesc) ? "" : $"\n[color=#fbbf24]Nội tại: {pDesc}[/color]";
		_detailRich.Text = $"[b]{d.Name}[/b]  [color=#94a3b8]({HybridItemDatabase.GetTierName(d.Tier)})[/color]\nChỉ số: [color=#38bdf8]{HybridItemDatabase.SummarizeStats(d.Stats)}[/color]{pLine}";

		foreach (Node ch in _detailSwitchBox.GetChildren()) ch.QueueFree();
		List<string> siblings = HybridItemDatabase.Instance.GetBranchSiblings(inst.ItemId);
		if (d.SwitchCost > 0 && siblings.Count > 0)
		{
			foreach (string sibId in siblings)
			{
				HybridItemDefinition sd = HybridItemDatabase.Instance.GetItem(sibId);
				ShortTagInfo tagInfo = HybridItemDatabase.Instance.GetShortTagInfo(sibId);
				var btn = new Button
				{
					Text = $"⇄ Đổi nhánh: {sd?.Name} ({tagInfo.Tag}) — {d.SwitchCost}G",
					Disabled = _inv.Gold < d.SwitchCost,
					FocusMode = FocusModeEnum.None
				};
				btn.AddThemeFontSizeOverride("font_size", 10);
				string sibCopy = sibId;
				btn.Pressed += () =>
				{
					if (_inv.SwitchBranch(category, sibCopy))
						_detailTooltip.Visible = false;
				};
				_detailSwitchBox.AddChild(btn);
			}
		}
		_detailTooltip.Visible = true;
	}

	private void OnActiveContainerChanged(HybridLootContainer3D container)
	{
		if (_activeContainer != null && IsInstanceValid(_activeContainer))
			_activeContainer.LootChanged -= OnContainerLootChanged;

		_activeContainer = container;
		if (_activeContainer != null && IsInstanceValid(_activeContainer))
			_activeContainer.LootChanged += OnContainerLootChanged;
		RefreshLootPopup();
	}

	private void OnContainerLootChanged(HybridLootContainer3D _) => RefreshLootPopup();

	private void RefreshLootPopup()
	{
		if (_lootPanel == null || !IsInstanceValid(_lootPanel)) return;
		if (_inv == null || _activeContainer == null || !IsInstanceValid(_activeContainer) || _activeContainer.IsQueuedForDeletion() || _activeContainer.LootItems.Count == 0)
		{
			_lootPanel.Visible = false;
			return;
		}

		_lootPanel.Visible = true;
		_lootTitleLbl.Text = "📦 " + _activeContainer.ContainerTitle;
		_btnQuickSalvage.Visible = _activeContainer.SourceType == HybridLootSourceType.DeathBox;

		foreach (Node ch in _lootRowsBox.GetChildren()) ch.QueueFree();

		var sorted = new List<HybridItemInstance>();
		var others = new List<HybridItemInstance>();
		foreach (HybridItemInstance item in _activeContainer.LootItems)
		{
			if (_activeContainer.IsRecommendedUpgrade(item, _inv)) sorted.Add(item);
			else others.Add(item);
		}
		sorted.AddRange(others);

		foreach (HybridItemInstance inst in sorted)
		{
			HybridItemDefinition d = inst.GetData();
			if (d == null) continue;
			bool isRec = _activeContainer.IsRecommendedUpgrade(inst, _inv);
			Color tierCol = HybridItemDatabase.GetTierColor(d.Tier);
			Color textCol = isRec ? new Color(0.42f, 0.98f, 0.62f) : tierCol.Lightened(0.25f);

			var row = new PanelContainer();
			row.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(new Color(0.10f, 0.14f, 0.21f, 0.95f), tierCol, 1, 6, 4, 3));
			var hb = new HBoxContainer();
			hb.AddThemeConstantOverride("separation", 6);
			row.AddChild(hb);

			string detailLine = d.Category == "CONSUMABLE"
				? HybridItemDatabase.GetPassiveDescription(d.PassiveId)
				: HybridItemDatabase.SummarizeStats(d.Stats);
			string stackPart = inst.StackCount > 1 ? $" x{inst.StackCount}" : "";
			string uid = inst.Uid;
			string itemName = d.Name;
			bool isConsumable = d.Category == "CONSUMABLE";

			// Bam truc tiep vao o vat pham de Doi / Trang bi (hoac Nhat neu la do tieu hao) — bo nut "Doi" thua
			var itemBtn = new Button
			{
				SizeFlagsHorizontal = SizeFlags.ExpandFill,
				Alignment = HorizontalAlignment.Left,
				FocusMode = FocusModeEnum.None,
				MouseDefaultCursorShape = CursorShape.PointingHand,
				Text = $"{(isRec ? "▲ ĐỀ CỬ " : "")}[T{d.Tier}] {d.Name}{stackPart}\n{detailLine}",
				TooltipText = isConsumable ? "Bấm để nhặt vật phẩm vào Ba lô" : "Bấm trực tiếp vào ô để trang bị / đổi đồ"
			};
			itemBtn.AddThemeFontSizeOverride("font_size", 11);
			itemBtn.AddThemeColorOverride("font_color", textCol);
			itemBtn.AddThemeColorOverride("font_hover_color", textCol.Lightened(0.18f));
			itemBtn.AddThemeColorOverride("font_pressed_color", Colors.White);
			itemBtn.AddThemeStyleboxOverride("normal", UiStyleFactory.CreateFlatBox(new Color(0.11f, 0.15f, 0.22f, 0.01f), Colors.Transparent, 0, 5, 6, 4));
			itemBtn.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(new Color(0.18f, 0.27f, 0.39f, 0.92f), textCol, 1, 5, 6, 4));
			itemBtn.AddThemeStyleboxOverride("pressed", UiStyleFactory.CreateFlatBox(new Color(0.24f, 0.36f, 0.50f, 0.98f), Colors.White, 1, 5, 6, 4));
			itemBtn.Pressed += () =>
			{
				if (_activeContainer == null || !IsInstanceValid(_activeContainer)) return;
				if (isConsumable)
				{
					_director?.PickConsumablesFromActiveContainer();
					PlayForgeChime();
				}
				else if (_inv != null && _activeContainer.SwapItem(uid, _inv))
				{
					PlayForgeChime();
					if (_director != null)
						_director.SpawnFloatingText(_director.WorldPosition + new Vector3(0f, 2.6f, 0f), $"⇄ {itemName}", textCol);
				}
			};
			hb.AddChild(itemBtn);

			if (_activeContainer.CanSalvageItem(inst, _inv))
			{
				int salvageAmt = d.SalvageGold * inst.StackCount;
				var btnSalv = new Button
				{
					Text = $"Rã +{salvageAmt}G",
					FocusMode = FocusModeEnum.None,
					MouseDefaultCursorShape = CursorShape.PointingHand,
					TooltipText = $"Phân rã {d.Name} để lấy +{salvageAmt} Vàng"
				};
				btnSalv.AddThemeFontSizeOverride("font_size", 11);
				btnSalv.AddThemeColorOverride("font_color", new Color(1.0f, 0.88f, 0.42f));
				btnSalv.AddThemeColorOverride("font_hover_color", Colors.White);
				btnSalv.AddThemeStyleboxOverride("normal", UiStyleFactory.CreateFlatBox(new Color(0.22f, 0.16f, 0.08f, 0.95f), new Color(0.88f, 0.68f, 0.24f), 1, 5, 8, 4));
				btnSalv.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(new Color(0.34f, 0.24f, 0.10f, 0.98f), new Color(1.0f, 0.86f, 0.36f), 1, 5, 8, 4));
				btnSalv.AddThemeStyleboxOverride("pressed", UiStyleFactory.CreateFlatBox(new Color(0.45f, 0.32f, 0.12f, 1.0f), Colors.White, 1, 5, 8, 4));
				btnSalv.Pressed += () =>
				{
					if (_activeContainer == null || !IsInstanceValid(_activeContainer) || _inv == null) return;
					int gained = _activeContainer.TrySalvage(uid, _inv);
					if (gained > 0)
					{
						PlayForgeChime();
						if (_director != null)
							_director.SpawnFloatingText(_director.WorldPosition + new Vector3(0f, 2.6f, 0f), $"+{gained}G (Rã đồ)", new Color(1.0f, 0.86f, 0.25f));
					}
				};
				hb.AddChild(btnSalv);
			}

			_lootRowsBox.AddChild(row);
		}
	}

	private void BuildUi()
	{
		// 1. BOTTOM-LEFT: 4 O Nang Cap Zero-Stop (2x2 gon gang, khong che Dragon Action Bar)
		var grid = new GridContainer { Columns = 2, MouseFilter = MouseFilterEnum.Ignore };
		grid.AddThemeConstantOverride("h_separation", 6);
		grid.AddThemeConstantOverride("v_separation", 6);
		AddChild(grid);
		grid.AnchorLeft = 0f; grid.AnchorRight = 0f;
		grid.AnchorTop = 1f; grid.AnchorBottom = 1f;
		grid.OffsetLeft = 10f; grid.OffsetTop = -140f;
		grid.OffsetRight = 228f; grid.OffsetBottom = -10f;

		for (int i = 0; i < SlotOrder.Length; i++)
		{
			string cat = SlotOrder[i];
			var card = new EquipCardView
			{
				Category = cat,
				SlotLabel = HybridItemDatabase.SlotLabels[cat],
				HotkeyLabel = SlotKeys[i]
			};
			card.ShortTapped += OnSlotShortTapped;
			card.HoldTriggered += OnSlotHoldTriggered;
			grid.AddChild(card);
			_cards[cat] = card;
		}

		// Luong 2: Hang the chon nhanh ngay phia tren 4 o do
		_branchBarHolder = new Control { Visible = false, MouseFilter = MouseFilterEnum.Ignore };
		AddChild(_branchBarHolder);
		_branchBarHolder.AnchorLeft = 0f; _branchBarHolder.AnchorRight = 0f;
		_branchBarHolder.AnchorTop = 1f; _branchBarHolder.AnchorBottom = 1f;
		_branchBarHolder.OffsetLeft = 10f; _branchBarHolder.OffsetTop = -226f;
		_branchBarHolder.OffsetRight = 590f; _branchBarHolder.OffsetBottom = -146f;

		_branchCardsHbox = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		_branchCardsHbox.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
		_branchCardsHbox.AddThemeConstantOverride("separation", 6);
		_branchBarHolder.AddChild(_branchCardsHbox);

		// Luong 3: Tooltip chi tiet & Chuyen nhanh cung bac
		_detailTooltip = new PanelContainer { Visible = false };
		_detailTooltip.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(new Color(0.05f, 0.08f, 0.14f, 0.94f), new Color(0.36f, 0.72f, 0.98f), 1, 8, 8, 6));
		AddChild(_detailTooltip);
		_detailTooltip.AnchorLeft = 0f; _detailTooltip.AnchorRight = 0f;
		_detailTooltip.AnchorTop = 1f; _detailTooltip.AnchorBottom = 1f;
		_detailTooltip.OffsetLeft = 10f; _detailTooltip.OffsetTop = -310f;
		_detailTooltip.OffsetRight = 340f; _detailTooltip.OffsetBottom = -146f;

		var dtVb = new VBoxContainer();
		dtVb.AddThemeConstantOverride("separation", 4);
		_detailTooltip.AddChild(dtVb);

		var dtHead = new HBoxContainer();
		dtVb.AddChild(dtHead);
		var dtTitle = new Label { Text = "CHI TIẾT & CHUYỂN NHÁNH", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		dtTitle.AddThemeFontSizeOverride("font_size", 10);
		dtTitle.AddThemeColorOverride("font_color", new Color(0.58f, 0.78f, 0.98f));
		dtHead.AddChild(dtTitle);
		var dtClose = new Button { Text = "✕", FocusMode = FocusModeEnum.None };
		dtClose.Pressed += () => _detailTooltip.Visible = false;
		dtHead.AddChild(dtClose);

		_detailRich = new RichTextLabel { BbcodeEnabled = true, FitContent = true, ScrollActive = false, MouseFilter = MouseFilterEnum.Ignore };
		_detailRich.AddThemeFontSizeOverride("normal_font_size", 11);
		_detailRich.AddThemeFontSizeOverride("bold_font_size", 11);
		dtVb.AddChild(_detailRich);

		_detailSwitchBox = new VBoxContainer();
		_detailSwitchBox.AddThemeConstantOverride("separation", 4);
		dtVb.AddChild(_detailSwitchBox);

		// 2. TOP-RIGHT (duoi thanh Utility Icons): Kill Feed + Bang Hom Xac / Ruong / Thinh Do
		var trVbox = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		trVbox.AddThemeConstantOverride("separation", 6);
		AddChild(trVbox);
		trVbox.AnchorLeft = 1f; trVbox.AnchorRight = 1f;
		trVbox.AnchorTop = 0f; trVbox.AnchorBottom = 0f;
		trVbox.OffsetLeft = -370f; trVbox.OffsetTop = 64f;
		trVbox.OffsetRight = -10f; trVbox.OffsetBottom = 460f;

		_killFeedBox = new VBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		_killFeedBox.AddThemeConstantOverride("separation", 4);
		trVbox.AddChild(_killFeedBox);

		_lootPanel = new PanelContainer { Visible = false };
		_lootPanel.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(new Color(0.07f, 0.09f, 0.15f, 0.94f), new Color(0.75f, 0.42f, 0.98f), 2, 10, 8, 6));
		trVbox.AddChild(_lootPanel);

		var lootInner = new VBoxContainer();
		lootInner.AddThemeConstantOverride("separation", 5);
		_lootPanel.AddChild(lootInner);

		var lootHead = new HBoxContainer();
		lootInner.AddChild(lootHead);
		_lootTitleLbl = new Label { Text = "📦 Hòm Xác", SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_lootTitleLbl.AddThemeFontSizeOverride("font_size", 13);
		lootHead.AddChild(_lootTitleLbl);

		_btnQuickSalvage = new Button
		{
			Text = "⚡ Rã đồ yếu",
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = CursorShape.PointingHand
		};
		_btnQuickSalvage.AddThemeFontSizeOverride("font_size", 11);
		_btnQuickSalvage.AddThemeColorOverride("font_color", new Color(1.0f, 0.88f, 0.42f));
		_btnQuickSalvage.AddThemeStyleboxOverride("normal", UiStyleFactory.CreateFlatBox(new Color(0.22f, 0.16f, 0.08f, 0.95f), new Color(0.88f, 0.68f, 0.24f), 1, 5, 8, 3));
		_btnQuickSalvage.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(new Color(0.36f, 0.26f, 0.10f, 0.98f), new Color(1.0f, 0.88f, 0.36f), 1, 5, 8, 3));
		_btnQuickSalvage.Pressed += () =>
		{
			if (_activeContainer != null && IsInstanceValid(_activeContainer) && _inv != null)
			{
				int gained = _activeContainer.SalvageAllInferior(_inv);
				if (gained > 0)
				{
					PlayForgeChime();
					if (_director != null)
						_director.SpawnFloatingText(_director.WorldPosition + new Vector3(0f, 2.6f, 0f), $"+{gained}G (Rã nhanh)", new Color(1.0f, 0.86f, 0.25f));
				}
			}
		};
		lootHead.AddChild(_btnQuickSalvage);

		_lootRowsBox = new VBoxContainer();
		_lootRowsBox.AddThemeConstantOverride("separation", 4);
		lootInner.AddChild(_lootRowsBox);

		// 3. BOTTOM-RIGHT: Cum 3 nut test nhanh (+1000G, Thinh Do, Hom Xac)
		var dbgBox = new VBoxContainer { Alignment = BoxContainer.AlignmentMode.End, MouseFilter = MouseFilterEnum.Ignore };
		dbgBox.AddThemeConstantOverride("separation", 4);
		AddChild(dbgBox);
		dbgBox.AnchorLeft = 1f; dbgBox.AnchorRight = 1f;
		dbgBox.AnchorTop = 1f; dbgBox.AnchorBottom = 1f;
		dbgBox.OffsetLeft = -118f; dbgBox.OffsetTop = -92f;
		dbgBox.OffsetRight = -10f; dbgBox.OffsetBottom = -10f;

		AddMiniTestBtn(dbgBox, "+1000G", () => _director?.DebugAddGold(1000));
		AddMiniTestBtn(dbgBox, "✈ Thính Đỏ", () => _director?.DebugDropAirdropNearPlayer());
		AddMiniTestBtn(dbgBox, "💀 Hòm Xác", () => _director?.DebugSpawnTestDeathBox());
	}

	private static void AddMiniTestBtn(VBoxContainer parent, string text, Action onClick)
	{
		var b = new Button { Text = text, CustomMinimumSize = new Vector2(104f, 22f), FocusMode = FocusModeEnum.None, MouseDefaultCursorShape = CursorShape.PointingHand };
		b.AddThemeFontSizeOverride("font_size", 10);
		b.AddThemeStyleboxOverride("normal", UiStyleFactory.CreateFlatBox(new Color(0.08f, 0.11f, 0.18f, 0.86f), new Color(0.32f, 0.42f, 0.56f), 1, 4, 4, 2));
		b.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(new Color(0.14f, 0.20f, 0.30f, 0.96f), UiStyleFactory.GoldTextColor, 1, 4, 4, 2));
		b.Pressed += onClick;
		parent.AddChild(b);
	}

	private void SetupForgeSfx()
	{
		_forgeSfx = new AudioStreamPlayer { VolumeDb = -8f };
		const int rate = 22050;
		int samples = (int)(rate * 0.15f);
		byte[] data = new byte[samples * 2];
		for (int i = 0; i < samples; i++)
		{
			float t = (float)i / rate;
			float env = Mathf.Exp(-t * 22f);
			float wave = (Mathf.Sin(Mathf.Tau * 1046.5f * t) * 0.65f + Mathf.Sin(Mathf.Tau * 1568f * t) * 0.35f) * env;
			short pcm = (short)Math.Clamp((int)(wave * 24000f), -32767, 32767);
			data[i * 2] = (byte)(pcm & 0xFF);
			data[i * 2 + 1] = (byte)((pcm >> 8) & 0xFF);
		}
		var wav = new AudioStreamWav
		{
			Format = AudioStreamWav.FormatEnum.Format16Bits,
			MixRate = rate,
			Stereo = false,
			Data = data
		};
		_forgeSfx.Stream = wav;
		AddChild(_forgeSfx);
	}

	private void PlayForgeChime()
	{
		if (_forgeSfx != null && IsInstanceValid(_forgeSfx) && DisplayServer.GetName() != "headless")
			_forgeSfx.Play();
	}
}
