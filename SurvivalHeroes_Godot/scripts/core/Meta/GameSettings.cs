using System;
using System.Text.Json;
using Godot;

namespace Godot3DArena.Core;

public enum GraphicsQualityPreset
{
	Low = 0,
	Medium = 1,
	High = 2
}

public static class GraphicsQualityExtensions
{
	public static string GetDisplayName(this GraphicsQualityPreset preset) => preset switch
	{
		GraphicsQualityPreset.Low => "Thấp",
		GraphicsQualityPreset.Medium => "Trung bình",
		GraphicsQualityPreset.High => "Cao",
		_ => "Trung bình"
	};

	public static string GetSummary(this GraphicsQualityPreset preset) => preset switch
	{
		GraphicsQualityPreset.Low => "Độ phân giải 3D 72% • Tắt bóng đổ thời gian thực • Tầm nhìn 78m (Khuyên dùng đạt 50–60 FPS trên máy yếu)",
		GraphicsQualityPreset.Medium => "Độ phân giải 3D 85% • Bóng đổ tầm gần 42m • Tầm nhìn 92m (Cân bằng hình ảnh & tốc độ)",
		GraphicsQualityPreset.High => "Độ phân giải 3D 100% • Bóng đổ 58m • Tầm nhìn 115m (Sắc nét tối đa)",
		_ => "Cân bằng hình ảnh & tốc độ"
	};

	public static float GetScale3D(this GraphicsQualityPreset preset) => preset switch
	{
		GraphicsQualityPreset.Low => 0.72f,
		GraphicsQualityPreset.Medium => 0.85f,
		GraphicsQualityPreset.High => 1.0f,
		_ => 0.85f
	};

	public static bool GetShadowsEnabled(this GraphicsQualityPreset preset) => preset != GraphicsQualityPreset.Low;

	public static float GetShadowMaxDistance(this GraphicsQualityPreset preset) => preset switch
	{
		GraphicsQualityPreset.Low => 0f,
		GraphicsQualityPreset.Medium => 42f,
		GraphicsQualityPreset.High => 58f,
		_ => 42f
	};

	public static float GetCameraFar(this GraphicsQualityPreset preset) => preset switch
	{
		GraphicsQualityPreset.Low => 78f,
		GraphicsQualityPreset.Medium => 92f,
		GraphicsQualityPreset.High => 115f,
		_ => 92f
	};
}

internal sealed class GameSettingsLocalDto
{
	public int MovementMode { get; set; } = (int)MovementControlMode.Keyboard;
	public int GraphicsQuality { get; set; } = (int)GraphicsQualityPreset.Medium;
}

/// <summary>
/// Singleton + Observer Pattern: dong bo cai dat che do di chuyen, che do tran va chat luong do hoa (FPS).
/// </summary>
public sealed class GameSettings
{
	public const string LocalSavePath = "user://game_settings_local.json";
	public static GameSettings Instance { get; } = new();

	private MovementControlMode _movementMode = MovementControlMode.Keyboard;
	private MatchMode _selectedMatchMode = MatchMode.Solo;
	private GraphicsQualityPreset _graphicsQuality = GraphicsQualityPreset.Medium;

	public event Action<MovementControlMode> MovementModeChanged;
	public event Action<MatchMode> MatchModeChanged;
	public event Action<GraphicsQualityPreset> GraphicsQualityChanged;

	private GameSettings()
	{
		LoadLocalIfPresent();
	}

	public MovementControlMode MovementMode
	{
		get => _movementMode;
		set
		{
			if (_movementMode == value) return;
			_movementMode = value;
			SaveLocal();
			MovementModeChanged?.Invoke(value);
		}
	}

	public MatchMode SelectedMatchMode
	{
		get => _selectedMatchMode;
		set
		{
			if (_selectedMatchMode == value) return;
			_selectedMatchMode = value;
			MatchModeChanged?.Invoke(value);
		}
	}

	public GraphicsQualityPreset GraphicsQuality
	{
		get => _graphicsQuality;
		set
		{
			if (_graphicsQuality == value) return;
			_graphicsQuality = value;
			SaveLocal();
			GraphicsQualityChanged?.Invoke(value);
		}
	}

	/// <summary>
	/// Ap dung tuc thi Chat luong do hoa (scaling_3d, bong do DirectionalLight3D, tam nhin Camera3D) len SceneTree hien tai.
	/// Giao dien 2D/HUD van giu nguyen do net 100%.
	/// </summary>
	public void ApplyGraphicsToTree(SceneTree tree)
	{
		if (tree == null) return;

		Viewport rootVp = tree.Root;
		if (rootVp != null)
		{
			rootVp.Scaling3DMode = Viewport.Scaling3DModeEnum.Bilinear;
			rootVp.Scaling3DScale = _graphicsQuality.GetScale3D();
		}

		Node currentScene = tree.CurrentScene;
		if (currentScene == null) return;

		bool shadowsOn = _graphicsQuality.GetShadowsEnabled();
		float shadowDist = _graphicsQuality.GetShadowMaxDistance();
		float camFar = _graphicsQuality.GetCameraFar();

		ApplyGraphicsRecursive(currentScene, shadowsOn, shadowDist, camFar);
		GD.Print($"[GameSettings] Applied graphics preset={_graphicsQuality} (scale3D={_graphicsQuality.GetScale3D():F2}, shadows={shadowsOn}, camFar={camFar:F0}m)");
	}

	private static void ApplyGraphicsRecursive(Node node, bool shadowsOn, float shadowDist, float camFar)
	{
		if (node is DirectionalLight3D light)
		{
			light.ShadowEnabled = shadowsOn;
			if (shadowsOn)
			{
				light.DirectionalShadowMode = DirectionalLight3D.ShadowMode.Orthogonal;
				light.DirectionalShadowBlendSplits = false;
				light.ShadowBlur = 0f;
				light.DirectionalShadowMaxDistance = shadowDist;
			}
		}
		else if (node is Camera3D cam && cam.Name == "MobaPlaytestCamera")
		{
			cam.Far = camFar;
		}

		int childCount = node.GetChildCount();
		for (int i = 0; i < childCount; i++)
		{
			ApplyGraphicsRecursive(node.GetChild(i), shadowsOn, shadowDist, camFar);
		}
	}

	private void SaveLocal()
	{
		try
		{
			var dto = new GameSettingsLocalDto
			{
				MovementMode = (int)_movementMode,
				GraphicsQuality = (int)_graphicsQuality
			};
			LocalJsonStorage.SaveText(LocalSavePath, JsonSerializer.Serialize(dto));
		}
		catch
		{
			// Khong chan gameplay neu khong luu duoc cai dat cuc bo
		}
	}

	private void LoadLocalIfPresent()
	{
		if (!LocalJsonStorage.TryReadText(LocalSavePath, out string json) || string.IsNullOrWhiteSpace(json))
			return;
		try
		{
			var dto = JsonSerializer.Deserialize<GameSettingsLocalDto>(json);
			if (dto == null) return;
			if (Enum.IsDefined(typeof(MovementControlMode), dto.MovementMode))
				_movementMode = (MovementControlMode)dto.MovementMode;
			if (Enum.IsDefined(typeof(GraphicsQualityPreset), dto.GraphicsQuality))
				_graphicsQuality = (GraphicsQualityPreset)dto.GraphicsQuality;
		}
		catch
		{
			// Bo qua file loi
		}
	}
}
