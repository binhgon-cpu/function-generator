# FPGA DDS Function Generator (Arty A7-35T + MCP4725 DAC)

## 1. Video demo chạy sản phẩm
[Video demo thực tế trên Google Drive](https://drive.google.com/drive/folders/1Azjhdbdl_Cp3Y5QFaS5gW6Wd_Xp1uWsa?usp=sharing)

## 2. Điều khiển

Hệ thống hỗ trợ **2 chế độ điều khiển** chuyển đổi trực tiếp bằng công tắc **`SW0`** (chân `A8`):

- `SW0 = 0` *(mặc định)*: Điều khiển độc lập bằng **nút nhấn cứng** trên board Arty A7-35T.
- `SW0 = 1`: Điều khiển từ máy tính qua **Vivado Hardware Manager (VIO)**.

### Trên Kit Arty A7-35T (`SW0 = 0`)

- **4 nút nhấn điều khiển** (`BTN0..BTN3`, đã qua bộ đồng bộ 2 tầng Flip-Flop và chống dội `20 ms`):
  - `BTN0` (chân `D9`): Chuyển vòng 4 dạng sóng theo thứ tự **Sin → Vuông → Tam giác → Răng cưa**.
  - `BTN1` (chân `C9`): Tăng nấc tần số (từ mức `0` lên tối đa mức `7`).
  - `BTN2` (chân `B9`): Giảm nấc tần số (từ mức `7` xuống tối thiểu mức `0`).
  - `BTN3` (chân `B8`): **Reset** đồng bộ (giữ pha về `0` khi đang nhấn giữ).
- **4 LED đơn (`LD4..LD7`)** hiển thị dạng sóng đang phát theo mã One-Hot (hoạt động ở cả chế độ Nút cứng và VIO):
  - `LD4` (chân `H5`): Sóng **Sin** (`sel = 00`) — *mặc định khi cấp nguồn*.
  - `LD5` (chân `J5`): Sóng **Vuông** (`sel = 01`).
  - `LD6` (chân `T9`): Sóng **Tam giác** (`sel = 10`).
  - `LD7` (chân `T10`): Sóng **Răng cưa** (`sel = 11`).
- **8 nấc tần số cài sẵn** khi điều chỉnh bằng `BTN1` / `BTN2` (mặc định khi cấp nguồn là **nấc 2 — `200 Hz`**):

| Nấc (`freq_idx`) | Tần số ngõ ra | Giá trị `FTW` (Hex) | Số mẫu DAC / chu kỳ (@ `86.8 kSPS`) |
| :---: | :---: | :---: | :---: |
| `0` | `50 Hz` | `0000_0863` | ~1736 mẫu |
| `1` | `100 Hz` | `0000_10C7` | ~868 mẫu |
| **`2` (Mặc định)** | **`200 Hz`** | **`0000_218E`** | **~434 mẫu** |
| `3` | `500 Hz` | `0000_53E3` | ~174 mẫu |
| `4` | `633 Hz` | `0000_6A33` | ~137 mẫu |
| `5` | `1000 Hz` | `0000_A7C6` | ~87 mẫu |
| `6` | `2000 Hz` | `0001_4F8B` | ~43 mẫu |
| `7` | `5000 Hz` | `0003_46DC` | ~17 mẫu |

### Qua Vivado Hardware Manager — VIO & ILA (`SW0 = 1`)

Khi gạt `SW0 = 1`, mở tab **`hw_vio_1`** trong Vivado Hardware Manager để điều khiển tùy ý:

- `vio_0_probe_out0` (`rst`, 1-bit): `0` = Chạy bình thường | `1` = Reset bộ tích lũy pha về `0`.
- `vio_0_probe_out1[1:0]` (`sel`, 2-bit):
  - `00` : Sóng **Sin**
  - `01` : Sóng **Vuông**
  - `10` : Sóng **Tam giác**
  - `11` : Sóng **Răng cưa**
- `vio_0_probe_out2[31:0]` (`ftw`, 32-bit Hex): Từ điều chỉnh tần số (Frequency Tuning Word), tính theo công thức:
  $$\text{FTW} = \text{round}\!\left(\frac{f_{\text{out}} \times 2^{32}}{100\,000\,000}\right)$$
  - Ví dụ: nhập `0000_218E` → `200 Hz`, `0000_6A33` → `633 Hz`, `0000_A7C6` → `1000 Hz`.
  - *(Lưu ý: giá trị khởi tạo mặc định của VIO là `0080_0000` tương ứng `195,3 kHz` vượt quá tốc độ lấy mẫu của DAC I2C; sau khi gạt `SW0 = 1`, hãy nhập lại giá trị FTW thấp như `0000_218E` và bấm Commit để quan sát sóng rõ nét trên máy hiện sóng).*
- Tab **`hw_ila_1`**: Thu bắt thời gian thực 1024 mẫu đồng thời cho cả 5 tín hiệu `sin[11:0]`, `sqr[11:0]`, `w_tri[11:0]`, `saw[11:0]`, `dac_data[11:0]`.
