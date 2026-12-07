# Auto_Update_NRO

Kho lưu trữ gói vá `.class` nhẹ cho server VIAM v5 (chỉ chứa file `.class` trong `eval-classes/`, tuyệt đối không chứa cấu hình DB, mật khẩu hay thông tin bí mật).

## Thành phần
- `manifest.json`: Phiên bản hiện tại, ghi chú, danh sách file và mã kiểm tra `sha256`.
- `patch.zip`: File nén chứa các `.class` vá đặt theo cấu trúc `eval-classes/...`.
- `patch-files.txt`: Danh sách đường dẫn `.class` cần đóng gói.
- `Build-And-Publish.ps1` / `Dong-Goi-Va-Push.cmd`: Công cụ đóng gói `patch.zip`, cập nhật `manifest.json`, commit và push lên nhánh `main`.
