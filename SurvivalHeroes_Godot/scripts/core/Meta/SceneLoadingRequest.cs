using System;

namespace Godot3DArena.Core;

/// <summary>
/// Du lieu truyen giua Lobby/HeroSelect sang LoadingScreen.tscn.
/// Khong can Autoload phu, reset an toan moi khi chuan bi vao tran.
/// </summary>
public static class SceneLoadingRequest
{
	public const string LoadingScenePath = "res://scenes/ui/LoadingScreen.tscn";
	public const string DefaultArenaScenePath = "res://scenes/playtest/PlaytestMap720.tscn";
	public const string DefaultReturnScenePath = "res://scenes/ui/Lobby.tscn";

	public static string TargetScenePath { get; private set; } = DefaultArenaScenePath;
	public static string ReturnScenePath { get; private set; } = DefaultReturnScenePath;
	public static string MapTitle { get; private set; } = "TÀN TÍCH AVALON • 720M";
	public static string ModeDisplayName { get; private set; } = "Đơn";
	public static string HeroDisplayName { get; private set; } = "Pháp Sư";
	public static string PlayerDisplayName { get; private set; } = "Chiến Binh";
	public static int TotalWarriors { get; private set; } = 12;

	public static void PrepareMatch(
		string targetScenePath,
		string modeDisplayName,
		string heroDisplayName,
		string playerDisplayName,
		string mapTitle = "TÀN TÍCH AVALON • 720M",
		int totalWarriors = 12,
		string returnScenePath = DefaultReturnScenePath)
	{
		TargetScenePath = string.IsNullOrWhiteSpace(targetScenePath) ? DefaultArenaScenePath : targetScenePath;
		ReturnScenePath = string.IsNullOrWhiteSpace(returnScenePath) ? DefaultReturnScenePath : returnScenePath;
		MapTitle = string.IsNullOrWhiteSpace(mapTitle) ? "TÀN TÍCH AVALON • 720M" : mapTitle;
		ModeDisplayName = string.IsNullOrWhiteSpace(modeDisplayName) ? "Đơn" : modeDisplayName;
		HeroDisplayName = string.IsNullOrWhiteSpace(heroDisplayName) ? "Pháp Sư" : heroDisplayName;
		PlayerDisplayName = string.IsNullOrWhiteSpace(playerDisplayName) ? "Chiến Binh" : playerDisplayName;
		TotalWarriors = Math.Clamp(totalWarriors, 2, 64);
	}
}
