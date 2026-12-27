package ui;

import combat.CombatEngine;
import core.Player;
import render.Direction;

import java.awt.*;
import java.awt.geom.Path2D;

/**
 * Bộ kết xuất Giao Diện Chỉ Số (HUD), Thanh 3 Kỹ Năng AOV và Vùng Chọn Kéo Thả trên PC.
 * Tách biệt khỏi GameCanvas theo nguyên lý Đơn Trách Nhiệm (Single Responsibility Principle - SRP).
 */
public final class DesktopHudRenderer {
    private DesktopHudRenderer() {}

    public static void renderHUD(Graphics2D g2d, int width, int height, Player player,
                                 String name, int hp, int maxHp, String stateName,
                                 int kills, int wave, int score, int monsterCount,
                                 int playerCount, int currentFps, boolean isOnline) {
        renderHUD(g2d, width, height, player, name, hp, maxHp, stateName,
                kills, wave, score, monsterCount, playerCount, currentFps, isOnline, "🎥 2.5D MOBA (55°)");
    }

    public static void renderHUD(Graphics2D g2d, int width, int height, Player player,
                                 String name, int hp, int maxHp, String stateName,
                                 int kills, int wave, int score, int monsterCount,
                                 int playerCount, int currentFps, boolean isOnline, String cameraModeLabel) {
        int hudX = 20;
        int hudY = 20;
        int barW = 220;
        int barH = 18;

        g2d.setColor(new Color(18, 20, 26, 220));
        g2d.fillRoundRect(hudX - 8, hudY - 8, barW + 110, 68, 12, 12);
        g2d.setColor(isOnline ? new Color(46, 204, 113) : new Color(60, 65, 80));
        g2d.drawRoundRect(hudX - 8, hudY - 8, barW + 110, 68, 12, 12);

        g2d.setFont(new Font("Segoe UI", Font.BOLD, 15));
        g2d.setColor(Color.WHITE);
        g2d.drawString("⚔️ " + name, hudX, hudY + 12);

        Color stateBadgeColor = stateName.equals("ATTACKING") ? Color.ORANGE :
                (stateName.equals("DEAD") ? Color.RED : (stateName.equals("MOVING") ? Color.CYAN : Color.LIGHT_GRAY));
        g2d.setFont(new Font("Segoe UI", Font.BOLD, 11));
        g2d.setColor(stateBadgeColor);
        g2d.drawString("[" + stateName + "]", hudX + 160, hudY + 12);

        g2d.setColor(new Color(40, 20, 20));
        g2d.fillRoundRect(hudX, hudY + 22, barW, barH, 8, 8);

        float hpPct = Math.max(0f, Math.min(1f, (float) hp / maxHp));
        Color barColor = hpPct > 0.5f ? new Color(46, 204, 113) : (hpPct > 0.25f ? new Color(241, 196, 15) : new Color(231, 76, 60));
        g2d.setColor(barColor);
        g2d.fillRoundRect(hudX, hudY + 22, (int) (barW * hpPct), barH, 8, 8);

        g2d.setColor(new Color(255, 255, 255, 80));
        g2d.drawRoundRect(hudX, hudY + 22, barW, barH, 8, 8);

        g2d.setFont(new Font("Segoe UI", Font.BOLD, 11));
        g2d.setColor(Color.WHITE);
        g2d.drawString(hp + " / " + maxHp + " HP", hudX + barW / 2 - 30, hudY + 36);

        if (isOnline) {
            g2d.setFont(new Font("Segoe UI", Font.BOLD, 11));
            g2d.setColor(new Color(46, 204, 113));
            g2d.drawString("● ĐANG KẾT NỐI SERVER (LERP 60FPS)", hudX, hudY + 54);
        }

        // TOP-CENTER
        g2d.setFont(new Font("Segoe UI", Font.BOLD, 18));
        g2d.setColor(new Color(255, 215, 0));
        String waveText = "ĐỢT " + wave + (isOnline ? " [PHÒNG ĐẤU MẠNG]" : "");
        int waveW = g2d.getFontMetrics().stringWidth(waveText);
        g2d.drawString(waveText, width / 2 - waveW / 2, 32);

        g2d.setFont(new Font("Segoe UI", Font.PLAIN, 12));
        g2d.setColor(Color.LIGHT_GRAY);
        String subWave = isOnline ? ("Người chơi trong phòng: " + playerCount)
                : ("Điểm: " + score + "  |  Hạ gục: " + kills + "  |  Quái còn: " + monsterCount);
        int subW = g2d.getFontMetrics().stringWidth(subWave);
        g2d.drawString(subWave, width / 2 - subW / 2, 50);

        // TOP-RIGHT
        g2d.setFont(new Font("Consolas", Font.BOLD, 12));
        g2d.setColor(new Color(46, 204, 113));
        g2d.drawString("🌲 ĐỒ HỌA: 2.5D NATURE ARENA", width - 245, 22);
        g2d.setColor(new Color(0, 229, 255));
        g2d.drawString("[V] " + (cameraModeLabel != null ? cameraModeLabel : "🎥 2.5D MOBA (55°)"), width - 245, 38);
        g2d.setColor(Color.GREEN);
        g2d.drawString(currentFps + " FPS (60Hz)", width - 245, 54);

        renderSkillBarAndGuide(g2d, width, height, player, isOnline);
    }

    private static void renderSkillBarAndGuide(Graphics2D g2d, int width, int height, Player p, boolean isOnline) {
        String[] skillTitles = {"[1/U] ⚡ XUNG KÍCH", "[2/I] 🔥 XOÁY LỬA", "[3/O] ☄️ THIÊN PHẠT"};
        String[] skillDescs = {"Lướt + Sát thương", "AoE + Hồi 18 HP", "ULTIMATE + Đẩy lùi"};
        Color[] skillColors = {new Color(0, 188, 212), new Color(255, 111, 0), new Color(170, 0, 255)};

        int boxW = 148;
        int boxH = 44;
        int gap = 14;
        int totalW = boxW * 3 + gap * 2;
        int startX = width / 2 - totalW / 2;
        int boxY = height - 88;

        for (int i = 0; i < 3; i++) {
            int skillId = i + 1;
            int bx = startX + i * (boxW + gap);
            double cd = p.getSkillCooldown(skillId);
            double maxCd = p.getSkillMaxCooldown(skillId);

            g2d.setColor(new Color(18, 22, 32, 230));
            g2d.fillRoundRect(bx, boxY, boxW, boxH, 10, 10);

            if (cd > 0.02) {
                float ratio = (float) Math.min(1.0, cd / maxCd);
                g2d.setColor(new Color(0, 0, 0, 170));
                g2d.fillRoundRect(bx, boxY, (int) (boxW * ratio), boxH, 10, 10);
                g2d.setColor(new Color(90, 95, 110));
            } else {
                g2d.setColor(skillColors[i]);
            }
            g2d.setStroke(new BasicStroke(2));
            g2d.drawRoundRect(bx, boxY, boxW, boxH, 10, 10);
            g2d.setStroke(new BasicStroke(1));

            g2d.setFont(new Font("Segoe UI", Font.BOLD, 12));
            g2d.setColor(cd > 0.02 ? new Color(160, 165, 180) : Color.WHITE);
            g2d.drawString(skillTitles[i], bx + 10, boxY + 18);

            g2d.setFont(new Font("Segoe UI", Font.BOLD, 11));
            if (cd > 0.02) {
                g2d.setColor(new Color(255, 215, 64));
                g2d.drawString(String.format("⏳ Hồi chiêu: %.1fs", cd), bx + 10, boxY + 35);
            } else {
                g2d.setColor(skillColors[i].brighter());
                g2d.drawString(skillDescs[i], bx + 10, boxY + 35);
            }
        }

        String guide = isOnline ? "🌐 ĐẤU MẠNG: [WASD]: Di chuyển | [SPACE/J]: Đánh | Giữ [1/2/3] hoặc Kéo ô chiêu -> Thả Tung Chiêu | [V]: Đổi Góc Camera"
                : "⌨️ CHƠI ĐƠN: [WASD]: Di chuyển | [SPACE/J]: Đánh | Giữ [1/2/3] hoặc Kéo ô chiêu (Chuột phải: Hủy) | [V]: Đổi Góc Camera";
        g2d.setFont(new Font("Segoe UI", Font.PLAIN, 12));
        FontMetrics fm = g2d.getFontMetrics();
        int gW = fm.stringWidth(guide);

        g2d.setColor(new Color(15, 17, 23, 200));
        g2d.fillRoundRect(width / 2 - gW / 2 - 12, height - 36, gW + 24, 26, 8, 8);
        g2d.setColor(new Color(200, 205, 220));
        g2d.drawString(guide, width / 2 - gW / 2, height - 19);
    }

    public static void renderSkillTargetIndicator(Graphics2D g2d, double sx, double sy,
                                                  Direction fallbackDir, int activeAimingSkill,
                                                  double aimX, double aimY) {
        renderSkillTargetIndicator(g2d, sx, sy, fallbackDir, activeAimingSkill, aimX, aimY, 0.68, 1.06);
    }

    public static void renderSkillTargetIndicator(Graphics2D g2d, double sx, double sy,
                                                  Direction fallbackDir, int activeAimingSkill,
                                                  double aimX, double aimY, double pitchTilt, double zoom) {
        double mag = Math.hypot(aimX, aimY);
        if (mag < 0.06 && fallbackDir != null) {
            aimX = fallbackDir.getDirX() * (activeAimingSkill == 1 ? 1.0 : 0.55);
            aimY = fallbackDir.getDirY() * (activeAimingSkill == 1 ? 1.0 : 0.55);
            mag = Math.hypot(aimX, aimY);
        }
        if (mag > 1.0) {
            aimX /= mag;
            aimY /= mag;
            mag = 1.0;
        }

        Color mainColor = (activeAimingSkill == 1) ? new Color(0, 229, 255)
                : ((activeAimingSkill == 2) ? new Color(255, 145, 0) : new Color(224, 64, 251));

        double ratio = Math.max(0.45, Math.min(1.0, pitchTilt)); // Đồng bộ tỷ lệ nén mặt đất với Camera2D
        double zMul = Math.max(0.8, zoom);

        if (activeAimingSkill == 1) {
            int range = (int) (CombatEngine.SKILL1_MAX_RANGE * zMul);
            int rangeY = (int) (range * ratio);
            double ux = (mag > 0.01) ? (aimX / mag) : 0.0;
            double uy = (mag > 0.01) ? (aimY / mag) : 1.0;
            double endX = sx + ux * range;
            double endY = sy + uy * range * ratio;

            // Vành elip 2.5D giới hạn tầm lướt quanh chân tướng
            g2d.setColor(new Color(mainColor.getRed(), mainColor.getGreen(), mainColor.getBlue(), 28));
            g2d.fillOval((int) sx - range, (int) sy - rangeY, range * 2, rangeY * 2);
            g2d.setColor(new Color(mainColor.getRed(), mainColor.getGreen(), mainColor.getBlue(), 140));
            g2d.setStroke(new BasicStroke(2f));
            g2d.drawOval((int) sx - range, (int) sy - rangeY, range * 2, rangeY * 2);

            double px = -uy;
            double py = ux * ratio;
            double halfW = 24.0;
            double headLen = 34.0;
            double bodyEndX = endX - ux * headLen;
            double bodyEndY = endY - uy * headLen * ratio;

            Path2D arrow = new Path2D.Double();
            arrow.moveTo(sx + px * halfW, sy + py * halfW);
            arrow.lineTo(bodyEndX + px * halfW, bodyEndY + py * halfW);
            arrow.lineTo(bodyEndX + px * (halfW * 1.65), bodyEndY + py * (halfW * 1.65));
            arrow.lineTo(endX, endY);
            arrow.lineTo(bodyEndX - px * (halfW * 1.65), bodyEndY - py * (halfW * 1.65));
            arrow.lineTo(bodyEndX - px * halfW, bodyEndY - py * halfW);
            arrow.lineTo(sx - px * halfW, sy - py * halfW);
            arrow.closePath();

            g2d.setColor(new Color(mainColor.getRed(), mainColor.getGreen(), mainColor.getBlue(), 90));
            g2d.fill(arrow);
            g2d.setColor(new Color(mainColor.getRed(), mainColor.getGreen(), mainColor.getBlue(), 235));
            g2d.setStroke(new BasicStroke(3.5f));
            g2d.draw(arrow);
            g2d.setStroke(new BasicStroke(1f));
        } else {
            int maxRange = (int) ((activeAimingSkill == 2 ? CombatEngine.SKILL2_MAX_RANGE : CombatEngine.SKILL3_MAX_RANGE) * zMul);
            int maxRangeY = (int) (maxRange * ratio);
            int aoeRadius = (int) ((activeAimingSkill == 2 ? CombatEngine.SKILL2_AOE_RADIUS : CombatEngine.SKILL3_AOE_RADIUS) * zMul);
            int aoeRadiusY = (int) (aoeRadius * ratio);
            int targetX = (int) (sx + aimX * maxRange);
            int targetY = (int) (sy + aimY * maxRange * ratio);

            // 1. Vành elip 2.5D tầm thi triển quanh chân
            g2d.setColor(new Color(mainColor.getRed(), mainColor.getGreen(), mainColor.getBlue(), 22));
            g2d.fillOval((int) sx - maxRange, (int) sy - maxRangeY, maxRange * 2, maxRangeY * 2);
            g2d.setColor(new Color(mainColor.getRed(), mainColor.getGreen(), mainColor.getBlue(), 140));
            g2d.setStroke(new BasicStroke(2f));
            g2d.drawOval((int) sx - maxRange, (int) sy - maxRangeY, maxRange * 2, maxRangeY * 2);

            // Đường dẫn tia ngắm
            g2d.drawLine((int) sx, (int) sy, targetX, targetY);

            // 2. Vùng nổ AoE dạng hình Elip 2.5D bám mặt đất (2.5D Ground Decal)
            g2d.setColor(new Color(mainColor.getRed(), mainColor.getGreen(), mainColor.getBlue(), 75));
            g2d.fillOval(targetX - aoeRadius, targetY - aoeRadiusY, aoeRadius * 2, aoeRadiusY * 2);
            g2d.setColor(new Color(mainColor.getRed(), mainColor.getGreen(), mainColor.getBlue(), 240));
            g2d.setStroke(new BasicStroke(3.5f));
            g2d.drawOval(targetX - aoeRadius, targetY - aoeRadiusY, aoeRadius * 2, aoeRadiusY * 2);

            // 3. Cột sáng chỉ điểm 3D (Vertical Light Beam along Z-axis)
            g2d.setColor(new Color(mainColor.getRed(), mainColor.getGreen(), mainColor.getBlue(), 45));
            g2d.fillRect(targetX - 8, targetY - 60, 16, 60);
            g2d.setColor(new Color(mainColor.getRed(), mainColor.getGreen(), mainColor.getBlue(), 160));
            g2d.drawLine(targetX, targetY, targetX, targetY - 60);

            // Vòng tâm elip 2.5D bên trong
            g2d.setColor(new Color(255, 245, 180, 200));
            g2d.setStroke(new BasicStroke(1.8f));
            int innerRx = (int) (aoeRadius * 0.45);
            int innerRy = (int) (innerRx * ratio);
            g2d.drawOval(targetX - innerRx, targetY - innerRy, innerRx * 2, innerRy * 2);
            g2d.drawLine(targetX - 16, targetY, targetX + 16, targetY);
            g2d.drawLine(targetX, targetY - 10, targetX, targetY + 10);
            g2d.setStroke(new BasicStroke(1f));
        }
    }

    public static void renderGameOverOverlay(Graphics2D g2d, int width, int height) {
        g2d.setColor(new Color(0, 0, 0, 185));
        g2d.fillRect(0, 0, width, height);

        g2d.setFont(new Font("Segoe UI", Font.BOLD, 36));
        g2d.setColor(new Color(231, 76, 60));
        String title = "💀 CHIẾN BINH ĐÃ NGÃ XUỐNG!";
        int tw = g2d.getFontMetrics().stringWidth(title);
        g2d.drawString(title, width / 2 - tw / 2, height / 2 - 50);

        g2d.setFont(new Font("Segoe UI", Font.BOLD, 18));
        g2d.setColor(new Color(241, 196, 15));
        String prompt = "👉 NHẤN PHÍM [R] ĐỂ TÁI SINH VÀ PHỤC THÙ 👈";
        int pw = g2d.getFontMetrics().stringWidth(prompt);
        g2d.drawString(prompt, width / 2 - pw / 2, height / 2 + 30);
    }
}
