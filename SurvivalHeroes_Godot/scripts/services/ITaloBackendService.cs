using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Godot3DArena.Core;

namespace Godot3DArena.Services;

public readonly record struct AuthActionResult(bool Success, string Message, bool VerificationRequired = false);

/// <summary>
/// Interface theo nguyen ly Dependency Inversion (SOLID) tach biet giao dien UI voi backend Talo.
/// </summary>
public interface ITaloBackendService
{
	bool IsPluginReady { get; }
	bool HasAccessKey { get; }
	bool IsIdentified { get; }

	event Action<bool, string> IdentificationCompleted;

	Task<bool> IdentifyPlayerAsync(string identifier, string service = "username");
	Task<AuthActionResult> LoginAsync(string identifier, string password);
	Task<AuthActionResult> RegisterAsync(string identifier, string password, string email = "");
	Task<AuthActionResult> RequestPasswordResetAsync(string email);
	Task LogoutAsync();
	Task<string> LoadAetherSaveJsonAsync();
	Task<AuthActionResult> SaveAetherSaveJsonAsync(string contentJson);
	Task<string> LoadInventorySaveJsonAsync();
	Task<AuthActionResult> SaveInventorySaveJsonAsync(string contentJson);
	void PushProfilePropsToCloud();
	void TrackEvent(string eventName, IDictionary<string, string> props = null);
	bool TryAdjustCurrencyAndSync(CurrencyType type, int delta);
}
