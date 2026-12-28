using System;
using System.Linq;
using Godot;
using Godot3DArena.Core;

namespace Godot3DArena.UI;

/// <summary>
/// Bang thong ke noi ben phai man hinh (MATCH STATISTICS [I/X]) su dung khung gothic vang kim
/// stats_window_frame.png + nut tab stats_tab_active.png / stats_tab_inactive.png.
/// </summary>
public partial class MatchStatisticsOverlay : Control
{
	private const string WindowFramePath = "res://assets/ui/hud/stats_window_frame.png";
	private const string TabActivePath = "res://assets/ui/hud/stats_tab_active.png";
	private const string TabInactivePath = "res://assets/ui/hud/stats_tab_inactive.png";

	public event Action CloseRequested;

	private enum StatsTab { SquadDetails, Performance, MatchLog }

	private MatchTelemetryState _telemetry;

	private StyleBox _tabActiveStyle;
	private StyleBox _tabInactiveStyle;
	private StyleBoxFlat _sectionStyle;

	private Button _tabSquad;
	private Button _tabPerf;
	private Button _tabLog;
	private Control _viewSquad;
	private Control _viewPerf;
	private Control _viewLog;

	private Label _sumRankLbl;
	private Label _sumAliveLbl;
	private Label _sumKillsLbl;
	private Label _sumMetaLbl;
	private VBoxContainer _squadRowsBox;
	private Label _personalWeaponLbl;
	private Label _personalCombatLbl;
	private Label _personalEconLbl;
	private Label _netSpecLbl;

	private HeroRadarChartView _perfRadar;
	private Label _perfHeaderLbl;
	private Label _perfMetricsLbl;
	private Label _weaponEffLbl;
	private Label _econSurvLbl;
	private Label _sysNetLbl;

	private MatchLogCategory _logFilter = MatchLogCategory.All;
	private Button _btnLogAll;
	private Button _btnLogElim;
	private Button _btnLogSquad;
	private Button _btnLogSys;
	private VBoxContainer _logListBox;
	private Label _logFooterLbl;

	public void Initialize(MatchTelemetryState telemetry)
	{
		_telemetry = telemetry;
		if (_telemetry != null) _telemetry.LogUpdated += RefreshLogRows;
	}

	public override void _ExitTree()
	{
		if (_telemetry != null) _telemetry.LogUpdated -= RefreshLogRows;
	}

	public override void _Ready()
	{
		Name = "MatchStatisticsOverlay";
		Visible = false;
		MouseFilter = MouseFilterEnum.Stop;

		AnchorLeft = 1f;
		AnchorRight = 1f;
		AnchorTop = 0f;
		AnchorBottom = 0f;
		OffsetLeft = -408f;
		OffsetRight = -10f;
		OffsetTop = 58f;
		OffsetBottom = 578f;

		Texture2D actTex = UiIconHelper.Load(TabActivePath);
		Texture2D inactTex = UiIconHelper.Load(TabInactivePath);
		_tabActiveStyle = actTex != null
			? new StyleBoxTexture { Texture = actTex, TextureMarginLeft = 6, TextureMarginRight = 6, TextureMarginTop = 4, TextureMarginBottom = 4 }
			: UiStyleFactory.CreateFlatBox(new Color(0.32f, 0.25f, 0.14f), UiStyleFactory.GoldTextColor, 2, 4);
		_tabInactiveStyle = inactTex != null
			? new StyleBoxTexture { Texture = inactTex, TextureMarginLeft = 6, TextureMarginRight = 6, TextureMarginTop = 4, TextureMarginBottom = 4 }
			: UiStyleFactory.CreateFlatBox(new Color(0.08f, 0.11f, 0.18f), new Color(0.32f, 0.38f, 0.50f), 1, 4);

		_sectionStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.075f, 0.105f, 0.165f, 0.94f),
			new Color(0.24f, 0.31f, 0.44f, 0.72f), 1, 4, 8, 6);

		BuildLayout();
		SelectTab(StatsTab.SquadDetails);
	}

	public void RefreshLive()
	{
		if (!Visible || _telemetry == null) return;

		int personalKills = _telemetry.PersonalKills;
		int squadKills = _telemetry.SquadMembers.Sum(m => m.Kills);
		int fps = (int)Engine.GetFramesPerSecond();

		if (_sumRankLbl != null) _sumRankLbl.Text = "Squad Rank:\n#3 / 25 Teams";
		if (_sumAliveLbl != null) _sumAliveLbl.Text = $"Players Alive:\n{_telemetry.PlayersAlive:00} / {_telemetry.TotalPlayers}";
		if (_sumKillsLbl != null) _sumKillsLbl.Text = $"Total Squad Kills:\n{squadKills:00}";
		if (_sumMetaLbl != null) _sumMetaLbl.Text = $"Match Time: {_telemetry.FormatMatchTime()}     Circle: Circle #{_telemetry.CurrentCircle}";

		RefreshSquadTable();

		if (_personalWeaponLbl != null)
		{
			string wpnName = _telemetry.EquippedGear.TryGetValue("weapon", out MatchItemStack w) && w != null ? w.Name : "Trượng Aether";
			_personalWeaponLbl.Text = $"Weapon: {wpnName} (Lv.{_telemetry.HeroLevel}) - {_telemetry.DamageDealt:N0} dmg";
		}
		if (_personalCombatLbl != null)
		{
			float spd = _telemetry.HeroMoveSpeed * 40f;
			_personalCombatLbl.Text = $"Crit Rate: {_telemetry.CritRatePct}%   |   Armor Mitig.: {_telemetry.ArmorMitigPct}%   |   Move Speed: {spd:F0}";
		}
		if (_personalEconLbl != null)
			_personalEconLbl.Text = $"Gold: {_telemetry.MatchGoldEarned:N0}   |   Shards: {_telemetry.ShardsGathered}   |   Looted: {_telemetry.ItemsLooted}";
		if (_netSpecLbl != null)
			_netSpecLbl.Text = $"Ping: 24 ms     |     Loss: 0%     |     FPS: {fps:000} FPS";

		if (_perfHeaderLbl != null)
		{
			string pName = _telemetry.SquadMembers.Count > 0 ? _telemetry.SquadMembers[0].Name : "Player";
			_perfHeaderLbl.Text = $"Personal Combat Stats for {pName} (Lv.{_telemetry.HeroLevel})";
		}
		int atkS = Math.Clamp(1 + (_telemetry.DamageDealt / 180), 1, 5);
		int defS = Math.Clamp(2 + (_telemetry.DamageTaken / 60), 1, 5);
		int healS = Math.Clamp(1 + (_telemetry.HealingDone / 40), 1, 5);
		int spdS = Math.Clamp(2 + (int)(_telemetry.TotalDistanceMeters / 50f), 1, 5);
		int critS = Math.Clamp(_telemetry.CritRatePct / 8, 1, 5);
		_perfRadar?.SetStats(atkS, defS, critS, spdS, healS, new Color(0.95f, 0.78f, 0.36f));

		if (_perfMetricsLbl != null)
		{
			int kp = squadKills > 0 ? (int)((personalKills * 100f) / squadKills) : 0;
			_perfMetricsLbl.Text =
				$"Damage Dealt:   {_telemetry.DamageDealt:N0}  (Top 15%)\n" +
				$"Kill Participation:   {kp}%  ({personalKills}/{squadKills} Kills)\n" +
				$"Damage Taken:   {_telemetry.DamageTaken:N0}\n" +
				$"Healing / Shields:   {_telemetry.HealingDone:N0}\n" +
				$"Critical Hit Rate:   {_telemetry.CritRatePct}%";
		}
		if (_weaponEffLbl != null)
		{
			string wpnName = _telemetry.EquippedGear.TryGetValue("weapon", out MatchItemStack w) && w != null ? w.Name : "Trượng Aether";
			_weaponEffLbl.Text =
				$"⚔ {wpnName} (Lv.{_telemetry.HeroLevel}): {_telemetry.DamageDealt:N0} Dmg | {personalKills} Kills | {_telemetry.SkillHits} Hits";
		}
		if (_econSurvLbl != null)
		{
			_econSurvLbl.Text =
				$"Gold Earned: {_telemetry.MatchGoldEarned:N0} (#1 Squad)  |  Shards: {_telemetry.ShardsGathered}\n" +
				$"Chests Opened: {_telemetry.ChestsOpened}  |  Consumables Used: {_telemetry.ConsumablesUsed}\n" +
				$"Survival: {_telemetry.FormatMatchTime()} (Circle #{_telemetry.CurrentCircle})  |  Dist: {_telemetry.TotalDistanceMeters:F0}m";
		}
		if (_sysNetLbl != null)
		{
			double memGb = OS.GetStaticMemoryUsage() / (1024.0 * 1024.0 * 1024.0);
			_sysNetLbl.Text = $"Latency: 24 ms (Good)  |  FPS: {fps:000}\nPacket Loss: 0%  |  Memory: {memGb:F2} GB  |  GPU: 58°C";
		}

		if (_logFooterLbl != null)
			_logFooterLbl.Text = $"SQUAD KILLS: {squadKills:00}     |     PERSONAL KILLS: {personalKills:00}";
	}

	private void BuildLayout()
	{
		var frameTex = new TextureRect
		{
			Name = "StatsWindowFrameTex",
			Texture = UiIconHelper.Load(WindowFramePath),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.Scale
		};
		AddChild(frameTex);
		frameTex.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		var btnTopX = new Button { Flat = true, FocusMode = FocusModeEnum.None, MouseDefaultCursorShape = CursorShape.PointingHand };
		AddChild(btnTopX);
		btnTopX.AnchorLeft = 1f;
		btnTopX.AnchorRight = 1f;
		btnTopX.OffsetLeft = -34f;
		btnTopX.OffsetTop = 6f;
		btnTopX.OffsetRight = -4f;
		btnTopX.OffsetBottom = 34f;
		btnTopX.Pressed += () => CloseRequested?.Invoke();

		var btnBottomClose = new Button { Flat = true, FocusMode = FocusModeEnum.None, MouseDefaultCursorShape = CursorShape.PointingHand };
		AddChild(btnBottomClose);
		btnBottomClose.AnchorLeft = 0.25f;
		btnBottomClose.AnchorRight = 0.75f;
		btnBottomClose.AnchorTop = 1f;
		btnBottomClose.AnchorBottom = 1f;
		btnBottomClose.OffsetTop = -34f;
		btnBottomClose.OffsetBottom = -6f;
		btnBottomClose.Pressed += () => CloseRequested?.Invoke();

		var contentVBox = new VBoxContainer();
		contentVBox.AddThemeConstantOverride("separation", 6);
		AddChild(contentVBox);
		contentVBox.AnchorLeft = 0f;
		contentVBox.AnchorTop = 0f;
		contentVBox.AnchorRight = 1f;
		contentVBox.AnchorBottom = 1f;
		contentVBox.OffsetLeft = 16f;
		contentVBox.OffsetTop = 58f;
		contentVBox.OffsetRight = -16f;
		contentVBox.OffsetBottom = -36f;

		var tabRow = new HBoxContainer();
		tabRow.AddThemeConstantOverride("separation", 5);
		contentVBox.AddChild(tabRow);

		_tabSquad = CreateTabButton("SQUAD DETAILS", () => SelectTab(StatsTab.SquadDetails));
		_tabPerf = CreateTabButton("PERFORMANCE", () => SelectTab(StatsTab.Performance));
		_tabLog = CreateTabButton("MATCH LOG", () => SelectTab(StatsTab.MatchLog));
		tabRow.AddChild(_tabSquad);
		tabRow.AddChild(_tabPerf);
		tabRow.AddChild(_tabLog);

		var body = new Control { SizeFlagsVertical = SizeFlags.ExpandFill };
		contentVBox.AddChild(body);

		_viewSquad = BuildSquadTab();
		_viewPerf = BuildPerfTab();
		_viewLog = BuildLogTab();
		body.AddChild(_viewSquad);
		_viewSquad.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
		body.AddChild(_viewPerf);
		_viewPerf.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
		body.AddChild(_viewLog);
		_viewLog.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
	}

	private VBoxContainer BuildSquadTab()
	{
		var vbox = new VBoxContainer();
		vbox.AddThemeConstantOverride("separation", 6);

		PanelContainer sumP = CreateSection("MATCH SUMMARY", out VBoxContainer sumBox);
		var sumRow = new HBoxContainer();
		sumRow.AddThemeConstantOverride("separation", 8);
		_sumRankLbl = CreateLabel("Squad Rank:\n#3 / 25", UiStyleFactory.GoldTextColor, 11, true);
		_sumAliveLbl = CreateLabel("Players Alive:\n48 / 100", Colors.White, 11, true);
		_sumKillsLbl = CreateLabel("Total Squad Kills:\n03", new Color(0.98f, 0.72f, 0.45f), 11, true);
		sumRow.AddChild(_sumRankLbl);
		sumRow.AddChild(_sumAliveLbl);
		sumRow.AddChild(_sumKillsLbl);
		sumBox.AddChild(sumRow);
		_sumMetaLbl = CreateLabel("Match Time: 00:00   Circle: Circle #1", new Color(0.76f, 0.82f, 0.92f), 10);
		sumBox.AddChild(_sumMetaLbl);
		vbox.AddChild(sumP);

		PanelContainer tblP = CreateSection("SQUAD PERFORMANCE TABLE", out VBoxContainer tblBox);
		tblBox.AddChild(CreateLabel("Player             Kills  Ast  Damage  Heal   Status", new Color(0.64f, 0.71f, 0.82f), 9));
		_squadRowsBox = new VBoxContainer();
		_squadRowsBox.AddThemeConstantOverride("separation", 3);
		tblBox.AddChild(_squadRowsBox);
		vbox.AddChild(tblP);

		PanelContainer perP = CreateSection("PERSONAL DETAILED STATS", out VBoxContainer perBox);
		_personalWeaponLbl = CreateLabel("Weapon Mastery...", Colors.White, 10);
		_personalCombatLbl = CreateLabel("Crit / Armor...", new Color(0.84f, 0.89f, 0.96f), 10);
		_personalEconLbl = CreateLabel("Gold / Shards...", UiStyleFactory.GoldTextColor, 10);
		perBox.AddChild(_personalWeaponLbl);
		perBox.AddChild(_personalCombatLbl);
		perBox.AddChild(_personalEconLbl);
		vbox.AddChild(perP);

		PanelContainer netP = CreateSection("NETWORK & SPECS", out VBoxContainer netBox);
		_netSpecLbl = CreateLabel("Ping: 24 ms | Loss: 0% | FPS: 060", new Color(0.46f, 0.94f, 0.58f), 10);
		netBox.AddChild(_netSpecLbl);
		vbox.AddChild(netP);

		return vbox;
	}

	private void RefreshSquadTable()
	{
		if (_squadRowsBox == null || _telemetry == null) return;
		foreach (Node child in _squadRowsBox.GetChildren())
		{
			_squadRowsBox.RemoveChild(child);
			child.QueueFree();
		}

		foreach (SquadMemberSnapshot m in _telemetry.SquadMembers)
		{
			string nameCol = $"{m.Name} (Lv.{m.Level})";
			if (nameCol.Length > 17) nameCol = nameCol[..17];
			string line = $"{nameCol,-18} {m.Kills,2}    {m.Assists,2}   {m.Damage,5}  {m.Healing,4}   {m.Status}";

			var rowPanel = new PanelContainer();
			rowPanel.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(
				m.IsLocalPlayer ? new Color(0.11f, 0.21f, 0.29f, 0.88f) : new Color(0.08f, 0.11f, 0.17f, 0.7f),
				m.IsLocalPlayer ? new Color(0.28f, 0.62f, 0.82f, 0.85f) : new Color(0.20f, 0.26f, 0.36f, 0.45f), 1, 3, 5, 2));
			rowPanel.AddChild(CreateLabel(line, m.IsLocalPlayer ? new Color(0.64f, 0.94f, 0.86f) : new Color(0.86f, 0.90f, 0.96f), 9));
			_squadRowsBox.AddChild(rowPanel);
		}
	}

	private VBoxContainer BuildPerfTab()
	{
		var vbox = new VBoxContainer { Visible = false };
		vbox.AddThemeConstantOverride("separation", 6);

		PanelContainer overP = CreateSection("COMBAT PERFORMANCE OVERVIEW", out VBoxContainer overBox);
		_perfHeaderLbl = CreateLabel("Personal Combat Stats", new Color(0.80f, 0.86f, 0.95f), 10);
		overBox.AddChild(_perfHeaderLbl);

		var radarRow = new HBoxContainer();
		radarRow.AddThemeConstantOverride("separation", 8);
		_perfRadar = new HeroRadarChartView { CustomMinimumSize = new Vector2(114f, 114f) };
		radarRow.AddChild(_perfRadar);
		_perfMetricsLbl = CreateLabel("Damage Dealt: 0", Colors.White, 10, true);
		radarRow.AddChild(_perfMetricsLbl);
		overBox.AddChild(radarRow);
		overBox.AddChild(CreateLabel("Combat Badges:  🛡 First Strike   🛡 Survivor   🛡 Arcane Surge", UiStyleFactory.GoldTextColor, 9));
		vbox.AddChild(overP);

		PanelContainer wepP = CreateSection("WEAPON EFFICIENCY", out VBoxContainer wepBox);
		_weaponEffLbl = CreateLabel("Weapon 1 / 2...", Colors.White, 10);
		wepBox.AddChild(_weaponEffLbl);
		vbox.AddChild(wepP);

		PanelContainer ecoP = CreateSection("ECONOMY & SURVIVAL", out VBoxContainer ecoBox);
		_econSurvLbl = CreateLabel("Gold / Survival...", new Color(0.88f, 0.92f, 0.98f), 10);
		ecoBox.AddChild(_econSurvLbl);
		vbox.AddChild(ecoP);

		PanelContainer sysP = CreateSection("SYSTEM & NETWORK", out VBoxContainer sysBox);
		_sysNetLbl = CreateLabel("Latency / FPS...", new Color(0.46f, 0.94f, 0.58f), 10);
		sysBox.AddChild(_sysNetLbl);
		vbox.AddChild(sysP);

		return vbox;
	}

	private VBoxContainer BuildLogTab()
	{
		var vbox = new VBoxContainer { Visible = false };
		vbox.AddThemeConstantOverride("separation", 6);

		var filterRow = new HBoxContainer();
		filterRow.AddThemeConstantOverride("separation", 4);
		_btnLogAll = CreateTabButton("ALL EVENTS", () => SetLogFilter(MatchLogCategory.All), 9);
		_btnLogElim = CreateTabButton("ELIMINATIONS", () => SetLogFilter(MatchLogCategory.Eliminations), 9);
		_btnLogSquad = CreateTabButton("SQUAD", () => SetLogFilter(MatchLogCategory.Squad), 9);
		_btnLogSys = CreateTabButton("SYSTEM", () => SetLogFilter(MatchLogCategory.System), 9);
		filterRow.AddChild(_btnLogAll);
		filterRow.AddChild(_btnLogElim);
		filterRow.AddChild(_btnLogSquad);
		filterRow.AddChild(_btnLogSys);
		vbox.AddChild(filterRow);

		var scroll = new ScrollContainer { SizeFlagsVertical = SizeFlags.ExpandFill, HorizontalScrollMode = ScrollContainer.ScrollMode.Disabled };
		vbox.AddChild(scroll);

		_logListBox = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill };
		_logListBox.AddThemeConstantOverride("separation", 5);
		scroll.AddChild(_logListBox);

		var foot = new PanelContainer();
		foot.AddThemeStyleboxOverride("panel", _sectionStyle);
		_logFooterLbl = CreateLabel("SQUAD KILLS: 00   |   PERSONAL KILLS: 00", UiStyleFactory.GoldTextColor, 10);
		_logFooterLbl.HorizontalAlignment = HorizontalAlignment.Center;
		foot.AddChild(_logFooterLbl);
		vbox.AddChild(foot);

		SetLogFilter(MatchLogCategory.All);
		return vbox;
	}

	private void SetLogFilter(MatchLogCategory cat)
	{
		_logFilter = cat;
		_btnLogAll?.AddThemeStyleboxOverride("normal", cat == MatchLogCategory.All ? _tabActiveStyle : _tabInactiveStyle);
		_btnLogElim?.AddThemeStyleboxOverride("normal", cat == MatchLogCategory.Eliminations ? _tabActiveStyle : _tabInactiveStyle);
		_btnLogSquad?.AddThemeStyleboxOverride("normal", cat == MatchLogCategory.Squad ? _tabActiveStyle : _tabInactiveStyle);
		_btnLogSys?.AddThemeStyleboxOverride("normal", cat == MatchLogCategory.System ? _tabActiveStyle : _tabInactiveStyle);
		RefreshLogRows();
	}

	private void RefreshLogRows()
	{
		if (_logListBox == null || _telemetry == null || !IsInstanceValid(_logListBox)) return;
		foreach (Node child in _logListBox.GetChildren())
		{
			_logListBox.RemoveChild(child);
			child.QueueFree();
		}

		foreach (MatchLogEntry entry in _telemetry.MatchLogs)
		{
			if (_logFilter != MatchLogCategory.All && entry.Category != _logFilter) continue;
			var lbl = CreateLabel($"{entry.TimeTag}  {entry.IconGlyph}  [{entry.Tag}] {entry.Message}", Color.FromHtml(entry.ColorHex), 10);
			_logListBox.AddChild(lbl);
		}
	}

	private void SelectTab(StatsTab tab)
	{
		if (_viewSquad != null) _viewSquad.Visible = tab == StatsTab.SquadDetails;
		if (_viewPerf != null) _viewPerf.Visible = tab == StatsTab.Performance;
		if (_viewLog != null) _viewLog.Visible = tab == StatsTab.MatchLog;

		_tabSquad?.AddThemeStyleboxOverride("normal", tab == StatsTab.SquadDetails ? _tabActiveStyle : _tabInactiveStyle);
		_tabPerf?.AddThemeStyleboxOverride("normal", tab == StatsTab.Performance ? _tabActiveStyle : _tabInactiveStyle);
		_tabLog?.AddThemeStyleboxOverride("normal", tab == StatsTab.MatchLog ? _tabActiveStyle : _tabInactiveStyle);

		if (tab == StatsTab.MatchLog) RefreshLogRows();
		RefreshLive();
	}

	private PanelContainer CreateSection(string title, out VBoxContainer inner)
	{
		var panel = new PanelContainer();
		panel.AddThemeStyleboxOverride("panel", _sectionStyle);
		inner = new VBoxContainer();
		inner.AddThemeConstantOverride("separation", 4);
		panel.AddChild(inner);

		var hdr = CreateLabel(title, Colors.White, 10);
		inner.AddChild(hdr);
		return panel;
	}

	private Button CreateTabButton(string text, Action onClick, int fontSize = 10)
	{
		var btn = new Button
		{
			Text = text,
			CustomMinimumSize = new Vector2(0f, 25f),
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = CursorShape.PointingHand
		};
		btn.AddThemeFontSizeOverride("font_size", fontSize);
		btn.AddThemeColorOverride("font_color", Colors.White);
		btn.AddThemeStyleboxOverride("normal", _tabInactiveStyle);
		btn.AddThemeStyleboxOverride("hover", _tabActiveStyle);
		btn.Pressed += onClick;
		return btn;
	}

	private static Label CreateLabel(string text, Color color, int size, bool expandH = false)
	{
		var l = new Label
		{
			Text = text,
			AutowrapMode = TextServer.AutowrapMode.WordSmart,
			SizeFlagsHorizontal = expandH ? SizeFlags.ExpandFill : SizeFlags.Fill
		};
		l.AddThemeFontSizeOverride("font_size", size);
		l.AddThemeColorOverride("font_color", color);
		return l;
	}
}
