using System;
using System.Collections.Generic;
using Godot;

namespace Godot3DArena.Gameplay.Hybrid;

public sealed record MonsterSpawnDefinition(
	string Id,
	string DisplayName,
	string ModelPath,
	int RegionId,
	Vector2 SpawnXz,
	bool IsBoss,
	bool IsRanged,
	float MaxHp,
	float AttackDamage,
	float TargetHeight,
	float ColliderRadius);

/// <summary>
/// Danh muc 24 model 3D Quai Farm (18 con) va Boss Khu Vuc (6 con) theo dung 6 vung ban do Map 720 Solmourne.
/// Cache PackedScene trong bo nho de spawn/hoi sinh tuc thi khong khựng frame.
/// </summary>
public static class MonsterCatalog
{
	private static readonly Dictionary<string, PackedScene> SceneCache = new(StringComparer.OrdinalIgnoreCase);

	public static readonly MonsterSpawnDefinition[] AllSpawns =
	{
		// === KHU 1: TRUNG TAM THANH CO (Region 2) — gan diem dap (4, -65) ===
		new("k1_dao_tac", "Đạo Tặc Phố Chợ",
			"res://assets/models/monsters/Khu1_ThanhCo/01_DaoTacPhoCho.glb",
			2, new Vector2(-28f, 18f), false, false, 780f, 44f, 1.85f, 0.56f),
		new("k1_can_ve", "Cận Vệ Thành Tro",
			"res://assets/models/monsters/Khu1_ThanhCo/02_CanVeThanhTro.glb",
			2, new Vector2(-14f, -78f), false, false, 880f, 48f, 2.20f, 0.64f),
		new("k1_tho_ren", "Thợ Rèn Lò Than",
			"res://assets/models/monsters/Khu1_ThanhCo/03_ThoRenLoThan.glb",
			2, new Vector2(-88f, -50f), false, false, 960f, 52f, 2.48f, 0.72f),
		new("k1_boss_tuong", "Đại Tướng Quân Tro Tàn",
			"res://assets/models/monsters/Khu1_ThanhCo/BOSS_DaiTuongQuanTroTan.glb",
			2, new Vector2(26f, -82f), true, false, 2400f, 86f, 4.05f, 1.15f),

		// === KHU 2: TAY BAC NGUC LUU DAY (Region 0) ===
		new("k2_tu_nhan", "Tù Nhân Xích Sắt",
			"res://assets/models/monsters/Khu2_NgucLuuDay/01_TuNhanXichSat.glb",
			0, new Vector2(-105f, -210f), false, false, 800f, 46f, 1.80f, 0.56f),
		new("k2_cho_san", "Chó Săn Ngục Tối",
			"res://assets/models/monsters/Khu2_NgucLuuDay/02_ChoSanNgucToi.glb",
			0, new Vector2(-48f, -162f), false, false, 720f, 50f, 1.42f, 0.62f),
		new("k2_linh_gac", "Lính Gác Rêu Phong",
			"res://assets/models/monsters/Khu2_NgucLuuDay/03_LinhGacReuPhong.glb",
			0, new Vector2(-215f, -250f), false, false, 980f, 54f, 2.65f, 0.72f),
		new("k2_boss_cai_nguc", "Cai Ngục Phán Quyết",
			"res://assets/models/monsters/Khu2_NgucLuuDay/BOSS_CaiNgucPhanQuyet.glb",
			0, new Vector2(-150f, -235f), true, false, 2450f, 88f, 3.95f, 1.15f),

		// === KHU 3: TAY NAM TANG KIM & MO KHO BAU (Region 4) ===
		new("k3_goblin", "Goblin Đào Mỏ",
			"res://assets/models/monsters/Khu3_MoKhoBau/01_GoblinDaoMo.glb",
			4, new Vector2(-188f, 102f), false, false, 740f, 44f, 1.55f, 0.55f),
		new("k3_bo_cap", "Bọ Cạp Quặng Vàng",
			"res://assets/models/monsters/Khu3_MoKhoBau/02_BoCapQuangVang.glb",
			4, new Vector2(-225f, 240f), false, false, 860f, 50f, 1.90f, 0.72f),
		new("k3_tho_mo", "Thợ Mỏ Dung Nham",
			"res://assets/models/monsters/Khu3_MoKhoBau/03_ThoMoDungNham.glb",
			4, new Vector2(-140f, 215f), false, false, 980f, 54f, 2.55f, 0.74f),
		new("k3_boss_cu_thach", "Cự Thạch Kim Tinh",
			"res://assets/models/monsters/Khu3_MoKhoBau/BOSS_CuThachKimTinh.glb",
			4, new Vector2(-178f, 210f), true, false, 2600f, 90f, 4.10f, 1.25f),

		// === KHU 4: DONG BAC BO LAC & DI TICH RONG (Region 1) ===
		new("k4_chien_binh", "Chiến Binh Mặt Nạ Xương",
			"res://assets/models/monsters/Khu4_DiTichRong/01_ChienBinhMatNaXuong.glb",
			1, new Vector2(38f, -285f), false, false, 840f, 48f, 2.25f, 0.62f),
		new("k4_phap_su", "Pháp Sư Cột Đá Ngọc",
			"res://assets/models/monsters/Khu4_DiTichRong/02_PhapSuCotDaNgoc.glb",
			1, new Vector2(74f, -205f), false, true, 820f, 52f, 2.55f, 0.64f),
		new("k4_ho_ve_da", "Hộ Vệ Đá Cổ Đại",
			"res://assets/models/monsters/Khu4_DiTichRong/03_HoVeDaCoDai.glb",
			1, new Vector2(190f, -118f), false, false, 1020f, 54f, 2.60f, 0.78f),
		new("k4_boss_rong", "Rồng Cổ Đại Di Tích",
			"res://assets/models/monsters/Khu4_DiTichRong/BOSS_RongCoDaiDiTich.glb",
			1, new Vector2(185f, -195f), true, true, 2800f, 94f, 4.35f, 1.35f),

		// === KHU 5: TAY GIAO DUONG HUYET SAC (Region 3) ===
		new("k5_tin_do", "Tín Đồ Lư Hương Đỏ",
			"res://assets/models/monsters/Khu5_GiaoDuong/01_TinDoLuHuongDo.glb",
			3, new Vector2(-185f, -45f), false, true, 800f, 48f, 2.10f, 0.60f),
		new("k5_tuong_quy", "Tượng Quỷ Đá Máu",
			"res://assets/models/monsters/Khu5_GiaoDuong/02_TuongQuyDaMau.glb",
			3, new Vector2(-230f, -85f), false, false, 920f, 52f, 2.25f, 0.74f),
		new("k5_ky_si", "Kỵ Sĩ Đền Thờ Huyết Sắc",
			"res://assets/models/monsters/Khu5_GiaoDuong/03_KySiDenThoHuyetSac.glb",
			3, new Vector2(-225f, -10f), false, false, 1040f, 56f, 2.70f, 0.76f),
		new("k5_boss_phan_quan", "Đại Phán Quan Huyết Sắc",
			"res://assets/models/monsters/Khu5_GiaoDuong/BOSS_DaiPhanQuanHuyetSac.glb",
			3, new Vector2(-262f, -48f), true, true, 2550f, 92f, 4.15f, 1.15f),

		// === KHU 6: DONG NAM NGHIA DIA & THAN DIEN (Region 5) ===
		new("k6_cung_thu", "Xương Khô Cung Thủ",
			"res://assets/models/monsters/Khu6_ThanDien/01_XuongKhoCungThu.glb",
			5, new Vector2(165f, 50f), false, true, 760f, 48f, 2.02f, 0.58f),
		new("k6_ac_quy", "Ác Quỷ Mộ Cổ",
			"res://assets/models/monsters/Khu6_ThanDien/02_AcQuyMoCo.glb",
			5, new Vector2(65f, 145f), false, false, 840f, 50f, 1.72f, 0.62f),
		new("k6_oan_linh", "Oan Linh Lưỡi Hái",
			"res://assets/models/monsters/Khu6_ThanDien/03_OanLinhLuoiHai.glb",
			5, new Vector2(175f, 170f), false, false, 940f, 56f, 2.55f, 0.68f),
		new("k6_boss_vu_su", "Vu Sư Thần Điện Hắc Ám",
			"res://assets/models/monsters/Khu6_ThanDien/BOSS_VuSuThanDienHacAm.glb",
			5, new Vector2(235f, 255f), true, true, 2650f, 94f, 4.25f, 1.15f)
	};

	public static PackedScene LoadModelScene(string modelPath)
	{
		if (string.IsNullOrWhiteSpace(modelPath)) return null;
		if (SceneCache.TryGetValue(modelPath, out PackedScene cached) && GodotObject.IsInstanceValid(cached))
			return cached;

		if (!ResourceLoader.Exists(modelPath))
			return null;

		PackedScene packed = ResourceLoader.Load<PackedScene>(modelPath);
		if (packed != null)
			SceneCache[modelPath] = packed;
		return packed;
	}
}
