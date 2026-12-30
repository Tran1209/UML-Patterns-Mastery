using System;
using System.Collections.Generic;
using Godot;
using Godot3DArena.Core;
using Godot3DArena.Services;

namespace Godot3DArena.UI;

/// <summary>
/// Controller dieu phoi man hinh Chon Nhan Vat (res://scenes/ui/HeroSelect.tscn).
/// Toan bo khung 4 The He Phai, 4 Thanh Chi So va 4 O Ky Nang da dat san trong HeroSelect.tscn de hien thi truc tiep tren 2D Editor.
/// </summary>
public partial class HeroSelectController : BaseUiScreenController
{
	[ExportCategory("Scene Navigation")]
	[Export(PropertyHint.File, "*.tscn")]
	public string LobbyScenePath { get; set; } = "res://scenes/ui/Lobby.tscn";

	[Export(PropertyHint.File, "*.tscn")]
	public string ArenaScenePath { get; set; } = "res://scenes/playtest/PlaytestMap720.tscn";

	private const int StatRowCount = 4;
	private const int MaxStatSegments = 5;
	private const int SkillSlotCount = 4;

	private Button _btnTopBack;
	private Button _btnBottomBack;
	private Button _btnSettings;
	private Button _btnEnterGame;

	private PanelContainer _classCrestBadge;
	private Label _crestCodeLabel;
	private Label _classTitleLabel;
	private Label _classEnglishLabel;
	private Label _classDescLabel;
	private HeroRadarChartView _radarChart;
	private Label _skillNameLabel;
	private Label _skillEffectLabel;

	private SubViewportContainer _stageViewportContainer;
	private Node3D _heroModelPivot;
	private Node3D _mageVisual3D;
	private LineEdit _nameInput;
	private Button _btnRandomName;

	private readonly Dictionary<HeroClassType, Button> _classCardButtons = new();
	private readonly List<Button> _skillButtons = new();
	private readonly List<Label> _skillShortLabels = new();
	private readonly List<Panel[]> _statRowSegments = new();

	private StyleBox _classCardNormalStyle;
	private StyleBox _classCardHoverStyle;
	private StyleBox _classCardActiveStyle;
	private StyleBoxFlat _segFilledStyle;
	private StyleBoxFlat _segEmptyStyle;

	private bool _isDraggingModel;
	private float _idleTime;
	private int _selectedSkillIndex;

	public override void _Ready()
	{
		ResolveNodes();
		BuildCachedStyles();
		BuildToastNotification("HeroSelectToastBanner", halfWidth: 240f, topOffset: 74f);
		InitializeSettingsOverlay(showLogoutButton: true);

		BindControls();

		if (_nameInput != null) _nameInput.Text = HeroSelectState.Instance.CharacterName;

		SelectHeroClass(HeroSelectState.Instance.SelectedClass, showFeedback: false);
		CallDeferred(nameof(RefreshAllButtonPivots));
	}

	public override void _Process(double delta)
	{
		if (_heroModelPivot == null || _mageVisual3D == null || !_mageVisual3D.Visible) return;

		_idleTime += (float)delta;
		Vector3 pos = _heroModelPivot.Position;
		pos.Y = 0.04f + Mathf.Sin(_idleTime * 2.1f) * 0.035f;
		_heroModelPivot.Position = pos;

		if (!_isDraggingModel)
		{
			_heroModelPivot.RotateY((float)delta * 0.25f);
		}
	}

	private void ResolveNodes()
	{
		_btnTopBack = GetNodeOrNull<Button>("TopLeftHeader/BtnTopBack");
		_btnBottomBack = GetNodeOrNull<Button>("BtnBottomBack");
		_btnSettings = GetNodeOrNull<Button>("TopRightBar/SettingsButton");
		_btnEnterGame = GetNodeOrNull<Button>("BtnEnterGame");

		const string infoRoot = "LeftInfoPanel/InfoVBox";
		_classCrestBadge = GetNodeOrNull<PanelContainer>($"{infoRoot}/ClassHeaderRow/ClassCrestBadge");
		_crestCodeLabel = GetNodeOrNull<Label>($"{infoRoot}/ClassHeaderRow/ClassCrestBadge/CrestCodeLabel");
		_classTitleLabel = GetNodeOrNull<Label>($"{infoRoot}/ClassHeaderRow/TitleCol/ClassTitleLabel");
		_classEnglishLabel = GetNodeOrNull<Label>($"{infoRoot}/ClassHeaderRow/TitleCol/ClassEnglishLabel");
		_classDescLabel = GetNodeOrNull<Label>($"{infoRoot}/ClassDescLabel");
		_radarChart = GetNodeOrNull<HeroRadarChartView>($"{infoRoot}/StatsRow/RadarChart");
		_skillNameLabel = GetNodeOrNull<Label>($"{infoRoot}/SkillDescPanel/SkillDescVBox/SkillNameLabel");
		_skillEffectLabel = GetNodeOrNull<Label>($"{infoRoot}/SkillDescPanel/SkillDescVBox/SkillEffectLabel");

		_statRowSegments.Clear();
		for (int r = 0; r < StatRowCount; r++)
		{
			var segs = new Panel[MaxStatSegments];
			for (int s = 0; s < MaxStatSegments; s++)
			{
				segs[s] = GetNodeOrNull<Panel>($"{infoRoot}/StatsRow/StatBarsVBox/StatRow_{r}/SegBox/Seg{s}");
			}
			_statRowSegments.Add(segs);
		}

		_skillButtons.Clear();
		_skillShortLabels.Clear();
		for (int i = 0; i < SkillSlotCount; i++)
		{
			Button skillBtn = GetNodeOrNull<Button>($"{infoRoot}/SkillsRow/SkillCol_{i}/BtnSkill");
			Label shortLbl = GetNodeOrNull<Label>($"{infoRoot}/SkillsRow/SkillCol_{i}/ShortLabel");
			if (skillBtn != null) _skillButtons.Add(skillBtn);
			if (shortLbl != null) _skillShortLabels.Add(shortLbl);
		}

		_classCardButtons.Clear();
		foreach (HeroClassDefinition hero in HeroSelectState.Instance.Catalog)
		{
			Button cardBtn = GetNodeOrNull<Button>($"RightClassPanel/BtnClass_{hero.Id}");
			if (cardBtn != null) _classCardButtons[hero.ClassType] = cardBtn;
		}

		_stageViewportContainer = GetNodeOrNull<SubViewportContainer>("CenterStageViewport");
		_heroModelPivot = GetNodeOrNull<Node3D>("CenterStageViewport/HeroSubViewport/HeroStage3D/HeroModelPivot");
		_mageVisual3D = GetNodeOrNull<Node3D>("CenterStageViewport/HeroSubViewport/HeroStage3D/HeroModelPivot/MageVisual3D");
		_nameInput = GetNodeOrNull<LineEdit>("BottomCenterNameBox/NameVBox/NameInputRow/NameInput");
		_btnRandomName = GetNodeOrNull<Button>("BottomCenterNameBox/NameVBox/NameInputRow/BtnRandomName");
	}

	private void BuildCachedStyles()
	{
		Texture2D normalTex = GD.Load<Texture2D>("res://assets/ui/frames/frame_menu_btn_normal.png");
		Texture2D hoverTex = GD.Load<Texture2D>("res://assets/ui/frames/frame_menu_btn_hover.png");

		if (normalTex != null && hoverTex != null)
		{
			_classCardNormalStyle = CreateOrnateFrameStyle(normalTex, 28f, 24f, 14f, 10f);
			_classCardHoverStyle = CreateOrnateFrameStyle(hoverTex, 28f, 24f, 14f, 10f);
			var activeStyle = CreateOrnateFrameStyle(hoverTex, 28f, 24f, 14f, 10f);
			activeStyle.ModulateColor = new Color(1.08f, 1.04f, 0.94f, 1f);
			_classCardActiveStyle = activeStyle;
		}
		else
		{
			_classCardNormalStyle = UiStyleFactory.CreateFlatBox(
				new Color(0.0509804f, 0.0823529f, 0.160784f, 0.82f),
				new Color(0.588235f, 0.486275f, 0.282353f, 0.72f),
				2, 10, marginH: 12, marginV: 10, shadowSize: 8);
			_classCardHoverStyle = UiStyleFactory.CreateFlatBox(
				new Color(0.105882f, 0.164706f, 0.301961f, 0.92f),
				new Color(0.952941f, 0.788235f, 0.411765f, 1f),
				2, 10, marginH: 12, marginV: 10, shadowSize: 10);
			_classCardActiveStyle = UiStyleFactory.CreateFlatBox(
				new Color(0.12549f, 0.196078f, 0.352941f, 0.95f),
				new Color(0.992157f, 0.886275f, 0.486275f, 1f),
				2, 10, marginH: 12, marginV: 10,
				shadowSize: 12, shadowColor: new Color(0.952941f, 0.788235f, 0.411765f, 0.36f), shadowOffset: Vector2.Zero);
		}

		_segFilledStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.952941f, 0.768627f, 0.282353f, 1f), Colors.Transparent, 0, 3);

		_segEmptyStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.180392f, 0.235294f, 0.352941f, 0.85f), Colors.Transparent, 0, 3);
	}

	private void RefreshSkillButtons(HeroClassDefinition hero)
	{
		for (int i = 0; i < _skillButtons.Count && i < hero.Skills.Count; i++)
		{
			HeroSkillDefinition skill = hero.Skills[i];
			Color accent = Color.FromHtml(skill.AccentColorHex);
			Button btn = _skillButtons[i];

			btn.Text = skill.Code;
			btn.TooltipText = $"{skill.Name}: {skill.Description}";
			btn.AddThemeStyleboxOverride("normal", CreateSkillBtnStyle(accent, isSelected: i == _selectedSkillIndex));
			btn.AddThemeStyleboxOverride("hover", CreateSkillBtnStyle(accent.Lightened(0.14f), isSelected: true));
			btn.AddThemeStyleboxOverride("pressed", CreateSkillBtnStyle(accent, isSelected: true));

			if (i < _skillShortLabels.Count && _skillShortLabels[i] != null)
			{
				_skillShortLabels[i].Text = skill.ShortLabel;
			}
		}

		SelectSkillPreview(hero, 0);
	}

	private static StyleBoxTexture CreateOrnateFrameStyle(Texture2D tex, float texMarginH, float texMarginV, float contentH, float contentV)
	{
		return new StyleBoxTexture
		{
			Texture = tex,
			TextureMarginLeft = texMarginH,
			TextureMarginRight = texMarginH,
			TextureMarginTop = texMarginV,
			TextureMarginBottom = texMarginV,
			ContentMarginLeft = contentH,
			ContentMarginRight = contentH,
			ContentMarginTop = contentV,
			ContentMarginBottom = contentV,
		};
	}

	private static StyleBoxFlat CreateSkillBtnStyle(Color accent, bool isSelected)
	{
		return UiStyleFactory.CreateFlatBox(
			new Color(accent.R * 0.34f, accent.G * 0.34f, accent.B * 0.34f, 0.96f),
			isSelected ? new Color(1f, 0.93f, 0.58f, 1f) : accent.Lightened(0.18f),
			isSelected ? 3 : 2, 10);
	}

	private void SelectSkillPreview(HeroClassDefinition hero, int skillIndex)
	{
		if (hero == null || hero.Skills.Count == 0) return;

		_selectedSkillIndex = Math.Clamp(skillIndex, 0, hero.Skills.Count - 1);
		HeroSkillDefinition skill = hero.Skills[_selectedSkillIndex];

		if (_skillNameLabel != null) _skillNameLabel.Text = $"[{skill.Code}] {skill.Name}";
		if (_skillEffectLabel != null) _skillEffectLabel.Text = skill.Description;

		for (int i = 0; i < _skillButtons.Count && i < hero.Skills.Count; i++)
		{
			Color accent = Color.FromHtml(hero.Skills[i].AccentColorHex);
			_skillButtons[i].AddThemeStyleboxOverride("normal", CreateSkillBtnStyle(accent, isSelected: i == _selectedSkillIndex));
		}
	}

	public void SelectHeroClass(HeroClassType classType, bool showFeedback = true)
	{
		HeroSelectState.Instance.SelectClass(classType);
		HeroClassDefinition hero = HeroSelectState.Instance.CurrentHero;
		Color accent = Color.FromHtml(hero.AccentColorHex);

		if (_crestCodeLabel != null) _crestCodeLabel.Text = hero.EmblemCode;
		if (_classCrestBadge != null)
		{
			_classCrestBadge.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(
				new Color(accent.R * 0.26f, accent.G * 0.26f, accent.B * 0.26f, 0.98f), accent, 2, 12));
		}

		if (_classTitleLabel != null) _classTitleLabel.Text = hero.VietnameseName;
		if (_classEnglishLabel != null) _classEnglishLabel.Text = hero.EnglishName;
		if (_classDescLabel != null) _classDescLabel.Text = hero.Description;

		_radarChart?.SetStats(hero.Attack, hero.Defense, hero.Difficulty, hero.Speed, hero.Magic, accent);
		UpdateStatSegments(0, hero.Attack);
		UpdateStatSegments(1, hero.Defense);
		UpdateStatSegments(2, hero.Speed);
		UpdateStatSegments(3, hero.Difficulty);

		_selectedSkillIndex = 0;
		RefreshSkillButtons(hero);

		if (_mageVisual3D != null) _mageVisual3D.Visible = hero.Has3DModel;
		if (_heroModelPivot != null) _heroModelPivot.Rotation = Vector3.Zero;

		foreach (KeyValuePair<HeroClassType, Button> pair in _classCardButtons)
		{
			bool isActive = pair.Key == classType;
			pair.Value.AddThemeStyleboxOverride("normal", isActive ? _classCardActiveStyle : _classCardNormalStyle);
			pair.Value.AddThemeStyleboxOverride("hover", isActive ? _classCardActiveStyle : _classCardHoverStyle);
			pair.Value.AddThemeStyleboxOverride("pressed", _classCardActiveStyle);
		}

		HeroSelectState.Instance.SaveToDisk();

		if (showFeedback)
		{
			ShowToast($"Đã chọn hệ phái: {hero.VietnameseName} ({hero.EnglishName})");
		}
	}

	private void UpdateStatSegments(int rowIndex, int filledCount)
	{
		if (rowIndex < 0 || rowIndex >= _statRowSegments.Count) return;

		Panel[] segments = _statRowSegments[rowIndex];
		int safeFill = Math.Clamp(filledCount, 0, segments.Length);
		for (int i = 0; i < segments.Length; i++)
		{
			segments[i]?.AddThemeStyleboxOverride("panel", i < safeFill ? _segFilledStyle : _segEmptyStyle);
		}
	}

	private void BindControls()
	{
		BindActionButton(_btnTopBack, OnBackToLobbyPressed, 1.08f);
		BindActionButton(_btnBottomBack, OnBackToLobbyPressed, ButtonHoverScale);
		BindActionButton(_btnSettings, ToggleSettingsOverlay, 1.06f);
		BindActionButton(_btnRandomName, OnRandomNamePressed, 1.06f);
		BindActionButton(_btnEnterGame, OnEnterGamePressed, 1.04f);

		foreach (KeyValuePair<HeroClassType, Button> pair in _classCardButtons)
		{
			HeroClassType targetType = pair.Key;
			BindActionButton(pair.Value, () => SelectHeroClass(targetType, showFeedback: true), 1.025f);
		}

		for (int i = 0; i < _skillButtons.Count; i++)
		{
			int skillIndex = i;
			BindActionButton(_skillButtons[i], () => SelectSkillPreview(HeroSelectState.Instance.CurrentHero, skillIndex), 1.06f);
		}

		if (_nameInput != null)
		{
			_nameInput.TextSubmitted += OnNameCommitted;
			_nameInput.FocusExited += () => OnNameCommitted(_nameInput.Text);
		}

		if (_stageViewportContainer != null)
		{
			_stageViewportContainer.MouseDefaultCursorShape = CursorShape.Move;
			_stageViewportContainer.GuiInput += OnStageGuiInput;
		}
	}

	private void OnStageGuiInput(InputEvent @event)
	{
		if (_mageVisual3D == null || !_mageVisual3D.Visible || _heroModelPivot == null) return;

		if (@event is InputEventMouseButton mouseBtn && mouseBtn.ButtonIndex == MouseButton.Left)
		{
			_isDraggingModel = mouseBtn.Pressed;
		}
		else if (@event is InputEventMouseMotion motion && _isDraggingModel)
		{
			_heroModelPivot.RotateY(motion.Relative.X * 0.012f);
		}
	}

	private void OnNameCommitted(string newName)
	{
		if (string.IsNullOrWhiteSpace(newName))
		{
			if (_nameInput != null) _nameInput.Text = HeroSelectState.Instance.CharacterName;
			return;
		}

		HeroSelectState.Instance.SetCharacterName(newName);
		if (_nameInput != null) _nameInput.Text = HeroSelectState.Instance.CharacterName;
		HeroSelectState.Instance.SaveToDisk();
	}

	private void OnRandomNamePressed()
	{
		string randomName = HeroSelectState.Instance.GenerateRandomName();
		HeroSelectState.Instance.SetCharacterName(randomName);
		if (_nameInput != null) _nameInput.Text = randomName;
		HeroSelectState.Instance.SaveToDisk();
		ShowToast($"Đã đổi tên nhân vật: {randomName}");
	}

	private void OnBackToLobbyPressed()
	{
		CommitPendingName();
		NavigateToScene(LobbyScenePath, "scene sảnh chính");
	}

	private void OnEnterGamePressed()
	{
		CommitPendingName();
		HeroClassDefinition hero = HeroSelectState.Instance.CurrentHero;

		TaloService.Instance?.TrackEvent("hero_entered_arena", new Dictionary<string, string>
		{
			["hero_class"] = hero.Id,
			["hero_name"] = HeroSelectState.Instance.CharacterName,
			["mode"] = GameSettings.Instance.SelectedMatchMode.ToString()
		});

		SceneLoadingRequest.PrepareMatch(
			targetScenePath: ArenaScenePath,
			modeDisplayName: GameSettings.Instance.SelectedMatchMode.GetDisplayName(),
			heroDisplayName: hero.VietnameseName,
			playerDisplayName: HeroSelectState.Instance.CharacterName,
			mapTitle: "TÀN TÍCH AVALON • 720M",
			totalWarriors: 12,
			returnScenePath: LobbyScenePath);

		GD.Print($"[HeroSelect] Vao tran voi {hero.VietnameseName} ({HeroSelectState.Instance.CharacterName}) -> LoadingScreen -> {ArenaScenePath}");
		NavigateToScene(SceneLoadingRequest.LoadingScenePath, "màn hình tải bản đồ", _btnEnterGame);
	}

	private void CommitPendingName()
	{
		if (_nameInput != null && !string.IsNullOrWhiteSpace(_nameInput.Text))
		{
			HeroSelectState.Instance.SetCharacterName(_nameInput.Text);
		}
		HeroSelectState.Instance.SaveToDisk();
	}

	private void RefreshAllButtonPivots()
	{
		CenterButtonPivot(_btnTopBack);
		CenterButtonPivot(_btnBottomBack);
		CenterButtonPivot(_btnSettings);
		CenterButtonPivot(_btnRandomName);
		CenterButtonPivot(_btnEnterGame);

		foreach (Button btn in _classCardButtons.Values) CenterButtonPivot(btn);
		foreach (Button btn in _skillButtons) CenterButtonPivot(btn);
	}
}
