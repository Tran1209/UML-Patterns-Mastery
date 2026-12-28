namespace Godot3DArena.Core;

/// <summary>
/// Che do dieu khien di chuyen nhan vat tren PC (chuyen doi trong Setting).
/// </summary>
public enum MovementControlMode
{
    Mouse,
    Keyboard
}

public static class MovementControlModeExtensions
{
    public static string GetDisplayName(this MovementControlMode mode) => mode switch
    {
        MovementControlMode.Mouse => "Chuot (MOBA / LOL)",
        MovementControlMode.Keyboard => "Ban phim (WASD)",
        _ => "Chuot (MOBA / LOL)"
    };

    public static string GetSummary(this MovementControlMode mode) => mode switch
    {
        MovementControlMode.Mouse =>
            "Chuot trai/phai: Di chuyen & khoa quai | S/H: Dung | Space/A: Danh | Q/W/R (1/2/3): Ky nang",
        MovementControlMode.Keyboard =>
            "W/A/S/D hoac Mui ten: Di chuyen 8 huong | Chuot trai/Space: Danh theo chuot | Q/E/R (1/2/3): Ky nang",
        _ => string.Empty
    };
}
