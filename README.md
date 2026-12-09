# SketchUp Backup & Restore (`v2.0`)

Bộ công cụ **Sao Lưu & Khôi Phục Toàn Diện Giao Diện SketchUp** (hỗ trợ SketchUp 2023 – 2026+ trên Windows 10/11 64-bit), phát triển bởi **CLV Design**.

## Tính năng chính (9 hạng mục tùy chọn)
1. **Giao diện (Toolbar, Khay Tray & Bố cục cửa sổ):** Giữ nguyên vị trí & trạng thái bật/ẩn của ABF, ZSU, Curic, Fredo...
2. **Shortcuts:** Phím tắt bàn phím trong `SharedPreferences.json`.
3. **Thiết lập Dimension:** Font, cỡ chữ, mũi tên, màu sắc và đường gióng.
4. **Thiết lập Text:** Cấu hình 3D Text & Leader Text.
5. **Thiết lập Units:** Đơn vị đo (`mm`/`cm`/`m`), độ chính xác và bước Snap.
6. **Templates (`.skp`):** Tự động ánh xạ đường dẫn Template mặc định theo User & phiên bản máy đích.
7. **Preferences:** AutoSave, kiểu click chuột, độ phân giải xuất ảnh...
8. **Cấu hình Plugins & Extensions:** Dữ liệu cấu hình sạch (tự loại bỏ định danh máy cũ).
9. **Thư mục Plugins (`.rb`/`.rbe`):** Đóng gói kèm toàn bộ plugin đang cài để chuyển máy mới 1 chạm.

## Sử dụng nhanh
- **Bảng điều khiển tổng:** Chạy `CONG_CU_GIAO_DIEN_SKETCHUP.bat`
- **Sao lưu nhanh:** Chạy `1_SAO_LUU_GIAO_DIEN.bat` (lịch sử bản lưu nằm tại `lich_su_sao_luu/`)
- **Khôi phục nhanh:** Chạy `2_KHOI_PHUC_GIAO_DIEN.bat`

## Đóng gói bộ cài đặt (`.exe` & Portable `.zip`)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\dong_goi.ps1 -IncludePortableZip
```
Bộ cài đặt phát hành tự động đồng bộ vào `D:\Chien_Rio\AI_Antygravity\Setup\App\SketchUp_Backup_Restore\`.
