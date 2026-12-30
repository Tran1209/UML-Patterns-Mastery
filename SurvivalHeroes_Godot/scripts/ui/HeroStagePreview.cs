using Godot;
using Godot3DArena.Core;

namespace Godot3DArena.UI;

/// <summary>
/// Component 3D SubViewport dung chung (Composition) hien thi Nhan Vat + Be Da Aether
/// dong bo truc tiep theo <see cref="HeroSelectState.Instance.SelectedClass"/> tren Lobby va Tui Do.
/// Ho tro hieu ung lo lung, tu xoay nhe va keo chuot trai de xoay 360 do.
/// </summary>
public partial class HeroStagePreview : Control
{
	[Export]
	public bool ShowClassBadge { get; set; } = true;

	[Export]
	public bool ShowPedestal { get; set; } = true;

	[Export]
	public bool ShowGroundShadow { get; set; } = false;

	[Export]
	public bool EnableHoverBob { get; set; } = true;

	[Export]
	public bool EnableAutoRotate { get; set; } = false;

	private SubViewportContainer _viewportContainer;
	private Node3D _pedestalGroup;
	private MeshInstance3D _groundShadow;
	private Node3D _heroModelPivot;
	private Node3D _mageVisual3D;
	private PanelContainer _classBadgePanel;
	private Label _classBadgeLabel;

	private bool _isDragging;
	private float _idleTime;

	public override void _Ready()
	{
		_viewportContainer = GetNodeOrNull<SubViewportContainer>("StageViewportContainer");
		_pedestalGroup = GetNodeOrNull<Node3D>("StageViewportContainer/HeroSubViewport/HeroStage3D/PedestalGroup");
		_groundShadow = GetNodeOrNull<MeshInstance3D>("StageViewportContainer/HeroSubViewport/HeroStage3D/GroundShadow");
		_heroModelPivot = GetNodeOrNull<Node3D>("StageViewportContainer/HeroSubViewport/HeroStage3D/HeroModelPivot");
		_mageVisual3D = GetNodeOrNull<Node3D>("StageViewportContainer/HeroSubViewport/HeroStage3D/HeroModelPivot/MageVisual3D");
		_classBadgePanel = GetNodeOrNull<PanelContainer>("ClassBadgePanel");
		_classBadgeLabel = GetNodeOrNull<Label>("ClassBadgePanel/ClassBadgeLabel");

		if (_viewportContainer != null)
		{
			_viewportContainer.MouseDefaultCursorShape = CursorShape.Move;
			_viewportContainer.GuiInput += OnStageGuiInput;
		}

		HeroSelectState.Instance.SelectionChanged += RefreshSelectedHero;
		RefreshSelectedHero();
	}

	public override void _ExitTree()
	{
		HeroSelectState.Instance.SelectionChanged -= RefreshSelectedHero;
	}

	public override void _Process(double delta)
	{
		if (_heroModelPivot == null || _mageVisual3D == null || !_mageVisual3D.Visible) return;

		if (EnableHoverBob)
		{
			_idleTime += (float)delta;
			Vector3 pos = _heroModelPivot.Position;
			pos.Y = 0.04f + Mathf.Sin(_idleTime * 2.1f) * 0.035f;
			_heroModelPivot.Position = pos;
		}

		if (EnableAutoRotate && !_isDragging)
		{
			_heroModelPivot.RotateY((float)delta * 0.25f);
		}
	}

	public void RefreshSelectedHero()
	{
		if (!IsInstanceValid(this)) return;

		HeroClassDefinition hero = HeroSelectState.Instance.CurrentHero;
		if (_pedestalGroup != null)
		{
			_pedestalGroup.Visible = ShowPedestal;
		}
		if (_groundShadow != null)
		{
			_groundShadow.Visible = ShowGroundShadow && hero.Has3DModel;
		}
		if (_mageVisual3D != null)
		{
			_mageVisual3D.Visible = hero.Has3DModel;
		}
		if (_heroModelPivot != null)
		{
			_heroModelPivot.Rotation = Vector3.Zero;
			if (!EnableHoverBob)
			{
				_heroModelPivot.Position = Vector3.Zero;
			}
		}

		if (_classBadgePanel != null)
		{
			_classBadgePanel.Visible = ShowClassBadge;
			if (ShowClassBadge)
			{
				Color accent = Color.FromHtml(hero.AccentColorHex);
				_classBadgePanel.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(
					new Color(0.06f, 0.09f, 0.17f, 0.88f),
					accent,
					borderWidth: 2,
					radius: 12,
					marginH: 12,
					marginV: 4));

				if (_classBadgeLabel != null)
				{
					_classBadgeLabel.Text = $"{hero.VietnameseName} ({hero.EnglishName})";
					_classBadgeLabel.AddThemeColorOverride("font_color", accent.Lightened(0.28f));
				}
			}
		}
	}

	private void OnStageGuiInput(InputEvent @event)
	{
		if (_mageVisual3D == null || !_mageVisual3D.Visible || _heroModelPivot == null) return;

		if (@event is InputEventMouseButton mb && mb.ButtonIndex == MouseButton.Left)
		{
			_isDragging = mb.Pressed;
		}
		else if (@event is InputEventMouseMotion motion && _isDragging)
		{
			_heroModelPivot.RotateY(motion.Relative.X * 0.012f);
		}
	}
}
