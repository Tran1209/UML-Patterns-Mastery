using System;
using System.Collections.Generic;

namespace Godot3DArena.Core;

public enum ShopTabType
{
	Shop,
	AuctionMarket,
	MysteryChest,
	TokenExchange
}

public enum ItemRarity
{
	Common,
	Uncommon,
	Rare,
	Epic,
	Legendary
}

public sealed record ShopOfferDefinition(
	string Id,
	string Name,
	string BadgeCode,
	string Description,
	CurrencyType Currency,
	int Price,
	ItemRarity Rarity,
	string GrantGemId = null,
	int GrantQuantity = 1,
	bool IsMysteryChest = false,
	string DiscountTag = null,
	string IconPath = null);

public sealed class AuctionListing
{
	public string ListingId { get; }
	public string ItemName { get; }
	public string BadgeCode { get; }
	public string SellerName { get; }
	public CurrencyType Currency { get; }
	public int Price { get; }
	public ItemRarity Rarity { get; }
	public string GrantGemId { get; }
	public bool IsOwnListing { get; }
	public bool IsSold { get; set; }

	public AuctionListing(
		string listingId,
		string itemName,
		string badgeCode,
		string sellerName,
		CurrencyType currency,
		int price,
		ItemRarity rarity,
		string grantGemId = null,
		bool isOwnListing = false)
	{
		ListingId = listingId;
		ItemName = itemName;
		BadgeCode = badgeCode;
		SellerName = sellerName;
		Currency = currency;
		Price = price;
		Rarity = rarity;
		GrantGemId = grantGemId;
		IsOwnListing = isOwnListing;
	}
}

/// <summary>
/// Singleton quan ly danh muc Cua Hang, Cho Dau Gia (da gop vao Cua Hang), Ruong Bi An va Doi Huy Hieu.
/// Pure C# (khong phu thuoc node Godot), dong bo mua ban truc tiep voi PlayerProfileState & AetherCircuitState.
/// </summary>
public sealed class ShopMarketState
{
	public static ShopMarketState Instance { get; } = new();

	public ShopTabType InitialTab { get; set; } = ShopTabType.Shop;

	public ShopOfferDefinition FeaturedChest { get; }
	public IReadOnlyList<ShopOfferDefinition> ShopOffers { get; }
	public IReadOnlyList<ShopOfferDefinition> MysteryChests { get; }
	public IReadOnlyList<ShopOfferDefinition> TokenExchanges { get; }
	public List<AuctionListing> AuctionListings { get; }
	public Dictionary<string, int> OwnedItems { get; } = new(StringComparer.OrdinalIgnoreCase);

	private int _nextListingSeq = 100;

	private ShopMarketState()
	{
		FeaturedChest = new ShopOfferDefinition(
			"legendary_chest",
			"RƯƠNG HUYỀN THOẠI",
			"RƯƠNG",
			"Mở nhận ngẫu nhiên Ngọc Mạch Aether bậc IV–V kèm Vàng thưởng",
			CurrencyType.Diamond,
			180,
			ItemRarity.Legendary,
			IsMysteryChest: true,
			DiscountTag: "-30%",
			IconPath: "res://assets/ui/icons/items/legendary_chest.png");

		// 6 vat pham khop chinh xac luoi 2x3 trong anh mau Cua Hang & Cho
		ShopOffers = new List<ShopOfferDefinition>
		{
			new("big_hp_potion", "Bình Máu Lớn", "HP", "Hồi phục nhanh 50% máu trong trận", CurrencyType.Gold, 500, ItemRarity.Uncommon, IconPath: "res://assets/ui/icons/items/big_hp_potion.png"),
			new("speed_charm", "Bùa Tăng Tốc", "SPD", "Tăng tốc độ chạy +20% trong 10 giây", CurrencyType.Gold, 1200, ItemRarity.Rare, IconPath: "res://assets/ui/icons/items/speed_charm.png"),
			new("rune_cloak", "Áo Choàng Cổ Ngữ", "ÁO", "Trang phục pháp sư cổ ngữ hiếm", CurrencyType.Gold, 8500, ItemRarity.Epic, IconPath: "res://assets/ui/icons/items/rune_cloak.png"),
			new("cooldown_gem", "Ngọc Hồi Chiêu IV", "HC IV", "+1 Ngọc Hồi Chiêu IV (-5% Hồi chiêu) vào Mạch Aether", CurrencyType.Token, 45, ItemRarity.Rare, GrantGemId: "tg_4"),
			new("gold_hammer", "Búa Rèn Vàng", "BÚA", "Vật phẩm nâng cấp & chế tạo hiếm", CurrencyType.Diamond, 120, ItemRarity.Legendary, IconPath: "res://assets/ui/icons/items/gold_hammer.png"),
			new("crystal_pack", "Ngọc Phép V", "PHÉP V", "+1 Ngọc Phép V (+14 ST phép) vào Mạch Aether", CurrencyType.Token, 60, ItemRarity.Rare, GrantGemId: "set_5")
		};

		MysteryChests = new List<ShopOfferDefinition>
		{
			new("bronze_chest", "Rương Đồng Cổ", "ĐỒNG", "Mở nhận 1 Ngọc bậc III–IV ngẫu nhiên", CurrencyType.Gold, 1000, ItemRarity.Uncommon, IsMysteryChest: true, IconPath: "res://assets/ui/icons/items/bronze_chest.png"),
			new("aether_chest", "Rương Tinh Thạch", "AETHER", "Tỷ lệ cao ra Ngọc Sét V / Ngọc Thời Gian IV", CurrencyType.Diamond, 90, ItemRarity.Epic, IsMysteryChest: true, IconPath: "res://assets/ui/icons/items/aether_chest.png"),
			FeaturedChest
		};

		TokenExchanges = new List<ShopOfferDefinition>
		{
			new("ex_set_5", "Ngọc Phép V", "PHÉP V", "+14 Sát thương phép (Kho Mạch Aether)", CurrencyType.Token, 60, ItemRarity.Rare, GrantGemId: "set_5"),
			new("ex_vatly_4", "Ngọc Công Vật Lý IV", "CÔNG IV", "+12 Công vật lý (Kho Mạch Aether)", CurrencyType.Token, 45, ItemRarity.Epic, GrantGemId: "vatly_4"),
			new("ex_hoa_4", "Ngọc Bạo Kích IV", "BẠO IV", "+10% Bạo kích (Kho Mạch Aether)", CurrencyType.Token, 45, ItemRarity.Epic, GrantGemId: "hoa_4"),
			new("ex_tg_4", "Ngọc Hồi Chiêu IV", "HC IV", "-5% Hồi chiêu (Kho Mạch Aether)", CurrencyType.Token, 45, ItemRarity.Rare, GrantGemId: "tg_4"),
			new("ex_menh_4", "Ngọc Máu IV", "MÁU IV", "+120 Máu tối đa (Kho Mạch Aether)", CurrencyType.Token, 45, ItemRarity.Legendary, GrantGemId: "menh_4"),
			new("ex_gio_3", "Ngọc Tốc Chạy III", "TỐC III", "+4% Tốc độ chạy (Kho Mạch Aether)", CurrencyType.Token, 30, ItemRarity.Uncommon, GrantGemId: "gio_3")
		};

		AuctionListings = new List<AuctionListing>
		{
			new("auc_01", "Ngọc Phép V", "PHÉP V", "MinhHuy", CurrencyType.Gold, 4200, ItemRarity.Rare, grantGemId: "set_5"),
			new("auc_02", "Ngọc Bạo Kích V", "BẠO V", "LinhChi", CurrencyType.Diamond, 95, ItemRarity.Legendary, grantGemId: "hoa_5"),
			new("auc_03", "Ngọc Máu IV", "MÁU IV", "HảiNam", CurrencyType.Gold, 2600, ItemRarity.Epic, grantGemId: "menh_4"),
			new("auc_04", "Ngọc Hồi Chiêu IV", "HC IV", "ThảoVy", CurrencyType.Gold, 2800, ItemRarity.Rare, grantGemId: "tg_4"),
			new("auc_05", "Ngọc Công Vật Lý V", "CÔNG V", "PhongVũ", CurrencyType.Gold, 4800, ItemRarity.Epic, grantGemId: "vatly_5"),
			new("auc_06", "Ngọc Tốc Chạy IV", "TỐC IV", "TuấnAnh", CurrencyType.Token, 35, ItemRarity.Uncommon, grantGemId: "gio_4")
		};
	}

	public void AddOwnedItem(string itemId, int quantity = 1)
	{
		if (string.IsNullOrWhiteSpace(itemId) || quantity <= 0) return;
		OwnedItems[itemId] = OwnedItems.TryGetValue(itemId, out int cur) ? cur + quantity : quantity;
	}

	public int GetOwnedItemCount(string itemId)
	{
		if (string.IsNullOrWhiteSpace(itemId)) return 0;
		return OwnedItems.TryGetValue(itemId, out int cur) ? cur : 0;
	}

	public AuctionListing CreatePlayerGemListing(string gemId, int priceGold, string sellerName)
	{
		AetherGemDefinition gem = AetherCircuitState.Instance.FindGem(gemId);
		if (gem == null || priceGold <= 0) return null;

		if (!AetherCircuitState.Instance.TryAdjustSavedGem(gem.Id, -1))
		{
			return null;
		}

		ItemRarity rarity = gem.PowerLevel >= 5 ? ItemRarity.Legendary : (gem.PowerLevel >= 4 ? ItemRarity.Epic : ItemRarity.Uncommon);
		var listing = new AuctionListing(
			$"auc_usr_{++_nextListingSeq}",
			gem.Name,
			gem.ShortLabel.Replace("\n", " "),
			string.IsNullOrWhiteSpace(sellerName) ? "Bạn" : sellerName,
			CurrencyType.Gold,
			priceGold,
			rarity,
			grantGemId: gem.Id,
			isOwnListing: true);

		AuctionListings.Insert(0, listing);
		return listing;
	}

	public bool CancelOwnListing(AuctionListing listing)
	{
		if (listing == null || !listing.IsOwnListing || listing.IsSold) return false;

		if (!string.IsNullOrWhiteSpace(listing.GrantGemId))
		{
			AetherCircuitState.Instance.TryAdjustSavedGem(listing.GrantGemId, 1);
		}

		AuctionListings.Remove(listing);
		return true;
	}

	public static string GetCurrencyLabel(CurrencyType type) => type switch
	{
		CurrencyType.Gold => "Vàng",
		CurrencyType.Diamond => "Kim cương",
		CurrencyType.Token => "Huy hiệu",
		_ => "Vàng"
	};

	public static string GetCurrencyIconPath(CurrencyType type) => type switch
	{
		CurrencyType.Gold => "res://assets/ui/icons/ui/currency_gold.png",
		CurrencyType.Diamond => "res://assets/ui/icons/ui/currency_diamond.png",
		CurrencyType.Token => "res://assets/ui/icons/ui/currency_token.png",
		_ => "res://assets/ui/icons/ui/currency_gold.png"
	};
}
