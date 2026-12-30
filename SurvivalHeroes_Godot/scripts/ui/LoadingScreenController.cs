using System;
using Godot;
using Godot3DArena.Core;

namespace Godot3DArena.UI;

/// <summary>
/// Man hinh tai ban do bat dong bo (ResourceLoader.LoadThreadedRequest) cho Survival Heroes 3D.
/// Hien thi thanh tien trinh vang anh kim, cac giai doan nap ban do 720m, va xoay vong meo sinh ton.
/// </summary>
public partial class LoadingScreenController : Control
{
	private const float MinShowcaseSeconds = 1.65f;
	private const float TipRotateSeconds = 2.8f;

	private static readonly string[] SurvivalTips =
	{
		"MẸO: Núp trong bụi cỏ rìa phế tích giúp tàng hình trước kẻ địch ngoài tầm nhìn.",
		"MẸO: Bước vào trong nhà, mái nhà tự động ẩn giúp bạn quan sát phục kích dễ hơn.",
		"MẸO: Rương Vàng chứa vũ khí bậc cao — đổi vũ khí sẽ thay đổi toàn bộ bộ kỹ năng Q / W / E / R.",
		"MẸO: Chú ý Vòng Bo Aether thu hẹp theo từng giai đoạn, đứng ngoài vòng bo sẽ mất máu liên tục.",
		"MẸO: Tận dụng tường đá và góc nhà để cắt tầm nhìn (Line of Sight) khi bị truy đuổi.",
		"MẸO: Dùng kỹ năng Lướt (Space) đúng lúc để né chiêu định hướng và vượt góc hẹp.",
		"MẸO: Phá thùng gỗ và hòm tiếp tế dọc đường để thu thập bình hồi phục và trang bị nhanh.",
		"MẸO: Kiểm tra Minimap thường xuyên để chọn lộ trình vào vòng bo an toàn nhất."
	};

	private TextureRect _bgImage;
	private Label _mapTitleLabel;
	private Label _matchMetaLabel;
	private Label _stageLabel;
	private Label _percentLabel;
	private ProgressBar _progressBar;
	private Label _tipLabel;
	private Label _spinnerLabel;
	private Button _btnFallbackBack;

	private string _targetScenePath;
	private bool _threadedStarted;
	private bool _threadedFailedFallback;
	private bool _sceneSwitched;
	private float _elapsed;
	private float _visualProgress;
	private float _realProgress;
	private bool _resourceReady;
	private float _tipTimer;
	private int _tipIndex;
	private readonly Godot.Collections.Array _progressBuffer = new();
	private readonly RandomNumberGenerator _rng = new();

	public override void _Ready()
	{
		_rng.Randomize();
		ResolveNodes();

		_targetScenePath = SceneLoadingRequest.TargetScenePath;
		if (_mapTitleLabel != null) _mapTitleLabel.Text = SceneLoadingRequest.MapTitle;
		if (_matchMetaLabel != null)
		{
			_matchMetaLabel.Text =
				$"CHẾ ĐỘ {SceneLoadingRequest.ModeDisplayName.ToUpperInvariant()}  •  " +
				$"{SceneLoadingRequest.TotalWarriors} CHIẾN BINH  •  " +
				$"{SceneLoadingRequest.HeroDisplayName.ToUpperInvariant()} ({SceneLoadingRequest.PlayerDisplayName})";
		}

		_tipIndex = _rng.RandiRange(0, SurvivalTips.Length - 1);
		if (_tipLabel != null) _tipLabel.Text = SurvivalTips[_tipIndex];

		if (_btnFallbackBack != null)
		{
			_btnFallbackBack.Visible = false;
			_btnFallbackBack.Pressed += ReturnToLobby;
		}

		StartThreadedLoad();
	}

	public override void _Process(double delta)
	{
		if (_sceneSwitched) return;

		float dt = (float)delta;
		_elapsed += dt;

		// Subtle slow Ken Burns motion on background
		if (_bgImage != null)
		{
			float s = 1.0f + Math.Min(0.055f, _elapsed * 0.012f);
			_bgImage.PivotOffset = _bgImage.Size * 0.5f;
			_bgImage.Scale = new Vector2(s, s);
		}

		// Pulsing gold rune diamond
		if (_spinnerLabel != null)
		{
			float pulse = 0.55f + 0.45f * Mathf.Sin(_elapsed * 5.0f);
			_spinnerLabel.Modulate = new Color(1f, 0.88f, 0.45f, pulse);
		}

		// Rotate survival tips smoothly
		_tipTimer += dt;
		if (_tipTimer >= TipRotateSeconds)
		{
			_tipTimer = 0f;
			_tipIndex = (_tipIndex + 1) % SurvivalTips.Length;
			RotateTipSmoothly(SurvivalTips[_tipIndex]);
		}

		if (!_threadedStarted) return;

		PollThreadedLoad();

		float minGate = Mathf.Clamp(_elapsed / MinShowcaseSeconds, 0f, 1f);
		float targetDisplay = (_resourceReady || _threadedFailedFallback) ? minGate : Math.Min(_realProgress, 0.94f);
		if (targetDisplay < minGate * 0.85f && !_resourceReady && !_threadedFailedFallback)
		{
			targetDisplay = Mathf.Lerp(targetDisplay, minGate * 0.85f, 0.5f);
		}

		_visualProgress = Mathf.MoveToward(_visualProgress, targetDisplay, dt * 1.15f);
		UpdateProgressUi(_visualProgress);

		if ((_resourceReady || _threadedFailedFallback) && _visualProgress >= 0.995f)
		{
			FinishAndSwitchScene();
		}
	}

	private void ResolveNodes()
	{
		_bgImage = GetNodeOrNull<TextureRect>("BackgroundImage");
		_mapTitleLabel = GetNodeOrNull<Label>("TopHeaderPanel/HeaderVBox/MapTitleLabel");
		_matchMetaLabel = GetNodeOrNull<Label>("TopHeaderPanel/HeaderVBox/MatchMetaLabel");
		_stageLabel = GetNodeOrNull<Label>("BottomTray/TrayVBox/ProgressHeaderRow/StageLabel");
		_percentLabel = GetNodeOrNull<Label>("BottomTray/TrayVBox/ProgressHeaderRow/PercentLabel");
		_spinnerLabel = GetNodeOrNull<Label>("BottomTray/TrayVBox/ProgressHeaderRow/SpinnerLabel");
		_progressBar = GetNodeOrNull<ProgressBar>("BottomTray/TrayVBox/LoadProgressBar");
		_tipLabel = GetNodeOrNull<Label>("BottomTray/TrayVBox/TipLabel");
		_btnFallbackBack = GetNodeOrNull<Button>("BottomTray/TrayVBox/BtnFallbackBack");
	}

	private void StartThreadedLoad()
	{
		if (string.IsNullOrWhiteSpace(_targetScenePath) || !ResourceLoader.Exists(_targetScenePath))
		{
			ShowLoadFailure($"Không tìm thấy bản đồ: {_targetScenePath}");
			return;
		}

		Error err = ResourceLoader.LoadThreadedRequest(_targetScenePath, "", useSubThreads: false);
		if (err != Error.Ok)
		{
			ShowLoadFailure($"Không thể khởi tạo tiến trình tải ({err}).");
			return;
		}

		_threadedStarted = true;
		UpdateProgressUi(0.02f);
	}

	private void PollThreadedLoad()
	{
		if (_resourceReady) return;

		_progressBuffer.Clear();
		ResourceLoader.ThreadLoadStatus status = ResourceLoader.LoadThreadedGetStatus(_targetScenePath, _progressBuffer);

		if (_progressBuffer.Count > 0)
		{
			_realProgress = Math.Max(_realProgress, (float)_progressBuffer[0].AsDouble());
		}

		switch (status)
		{
			case ResourceLoader.ThreadLoadStatus.InProgress:
				break;
			case ResourceLoader.ThreadLoadStatus.Loaded:
				_realProgress = 1.0f;
				_resourceReady = true;
				break;
			case ResourceLoader.ThreadLoadStatus.Failed:
			case ResourceLoader.ThreadLoadStatus.InvalidResource:
				// Some scenes with custom shaders/format=4 can reject background loading on GL Compatibility;
				// fall back cleanly to synchronous ChangeSceneToFile once bar completes.
				GD.Print($"[LoadingScreen] Threaded load status={status}, using safe main-thread handoff for {_targetScenePath}");
				_threadedFailedFallback = true;
				_realProgress = 1.0f;
				break;
		}
	}

	private void UpdateProgressUi(float normalized)
	{
		float clamped = Mathf.Clamp(normalized, 0f, 1f);
		int pct = Mathf.RoundToInt(clamped * 100f);

		if (_progressBar != null) _progressBar.Value = clamped * 100.0;
		if (_percentLabel != null) _percentLabel.Text = $"{pct}%";
		if (_stageLabel != null) _stageLabel.Text = GetStageText(clamped);
	}

	private static string GetStageText(float p)
	{
		if (p < 0.24f) return "Đang đồng bộ phòng đấu & kết nối chiến trường...";
		if (p < 0.52f) return "Đang dựng địa hình Tàn Tích Avalon 720m × 720m...";
		if (p < 0.80f) return "Đang nạp kiến trúc phế tích, bụi cỏ tàng hình & rương vàng...";
		if (p < 0.96f) return "Đang khởi tạo Vòng Bo Aether & đội hình chiến binh...";
		return "Chiến trường đã sẵn sàng — Chúc bạn sống sót!";
	}

	private void RotateTipSmoothly(string nextTip)
	{
		if (_tipLabel == null) return;
		Tween tw = CreateTween();
		tw.TweenProperty(_tipLabel, "modulate:a", 0.0f, 0.2f);
		tw.TweenCallback(Callable.From(() =>
		{
			if (IsInstanceValid(_tipLabel)) _tipLabel.Text = nextTip;
		}));
		tw.TweenProperty(_tipLabel, "modulate:a", 1.0f, 0.24f);
	}

	private void FinishAndSwitchScene()
	{
		_sceneSwitched = true;
		if (!_threadedFailedFallback)
		{
			Resource loaded = ResourceLoader.LoadThreadedGet(_targetScenePath);
			if (loaded is PackedScene packed)
			{
				Error err = GetTree().ChangeSceneToPacked(packed);
				if (err == Error.Ok) return;
				GD.Print($"[LoadingScreen] ChangeSceneToPacked err={err}, falling back to ChangeSceneToFile.");
			}
		}

		Error fallbackErr = GetTree().ChangeSceneToFile(_targetScenePath);
		if (fallbackErr != Error.Ok)
		{
			_sceneSwitched = false;
			ShowLoadFailure($"Không thể mở bản đồ ({fallbackErr}).");
		}
	}

	private void ShowLoadFailure(string message)
	{
		GD.PushError($"[LoadingScreen] {message}");
		if (_stageLabel != null)
		{
			_stageLabel.Text = message;
			_stageLabel.AddThemeColorOverride("font_color", new Color(0.99f, 0.51f, 0.51f, 1f));
		}
		if (_btnFallbackBack != null) _btnFallbackBack.Visible = true;
	}

	private void ReturnToLobby()
	{
		GetTree().ChangeSceneToFile(SceneLoadingRequest.ReturnScenePath);
	}
}
