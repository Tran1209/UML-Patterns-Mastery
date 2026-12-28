using System.Threading.Tasks;
using Godot;
using Godot3DArena.Core;

namespace Godot3DArena.Services;

/// <summary>
/// Single Responsibility Coordinator cho dong bo du lieu cuc bo (user://) + Talo Cloud Saves
/// dung chung giua Mach Aether, Cua Hang va Tui Do.
/// </summary>
public static class CloudSaveCoordinator
{
	public const string LocalAetherPath = "user://aether_circuit_local.json";
	public const string LocalInventoryPath = "user://inventory_local.json";

	public static void LoadAetherLocalIfPresent()
	{
		if (LocalJsonStorage.TryReadText(LocalAetherPath, out string json))
		{
			AetherCircuitState.Instance.TryLoadFromJson(json);
		}
	}

	public static void LoadInventoryLocalIfPresent()
	{
		if (LocalJsonStorage.TryReadText(LocalInventoryPath, out string json))
		{
			InventoryState.Instance.TryLoadFromJson(json);
		}
	}

	public static async Task<AuthActionResult> SaveAetherAsync()
	{
		string json = AetherCircuitState.Instance.SerializeToJson();
		LocalJsonStorage.SaveText(LocalAetherPath, json);

		if (TaloService.Instance != null && TaloService.Instance.IsIdentified)
		{
			return await TaloService.Instance.SaveAetherSaveJsonAsync(json);
		}

		return new AuthActionResult(false, "lưu cục bộ");
	}

	public static async Task<AuthActionResult> SaveInventoryAsync()
	{
		string json = InventoryState.Instance.SerializeToJson();
		LocalJsonStorage.SaveText(LocalInventoryPath, json);

		if (TaloService.Instance != null && TaloService.Instance.IsIdentified)
		{
			return await TaloService.Instance.SaveInventorySaveJsonAsync(json);
		}

		return new AuthActionResult(false, "lưu cục bộ");
	}

	public static async Task<bool> PullAetherFromCloudAsync()
	{
		if (TaloService.Instance == null || !TaloService.Instance.HasAccessKey) return false;

		if (!TaloService.Instance.IsIdentified)
		{
			await TaloService.Instance.IdentifyPlayerAsync(PlayerProfileState.Instance.Identifier);
		}

		string cloudJson = await TaloService.Instance.LoadAetherSaveJsonAsync();
		if (string.IsNullOrWhiteSpace(cloudJson)) return false;

		if (AetherCircuitState.Instance.TryLoadFromJson(cloudJson))
		{
			LocalJsonStorage.SaveText(LocalAetherPath, cloudJson);
			GD.Print("[CloudSaveCoordinator] Da dong bo du lieu Mach Aether tu Talo Cloud.");
			return true;
		}

		return false;
	}

	public static async Task<bool> PullInventoryFromCloudAsync()
	{
		if (TaloService.Instance == null || !TaloService.Instance.HasAccessKey) return false;

		if (!TaloService.Instance.IsIdentified)
		{
			await TaloService.Instance.IdentifyPlayerAsync(PlayerProfileState.Instance.Identifier);
		}

		string cloudJson = await TaloService.Instance.LoadInventorySaveJsonAsync();
		if (string.IsNullOrWhiteSpace(cloudJson)) return false;

		if (InventoryState.Instance.TryLoadFromJson(cloudJson))
		{
			LocalJsonStorage.SaveText(LocalInventoryPath, cloudJson);
			GD.Print("[CloudSaveCoordinator] Da dong bo Tui Do tu Talo Cloud Saves.");
			return true;
		}

		return false;
	}
}
