# ESP32-C3 多模块集成系统：最终设备与 Agent 实验实施规范

> 硬件版本：REV 3.2（最终设备清单与接线冻结版）  
> 文档修订：FINAL v2.0（ESP32-C3 主控与逐脚接口详解；硬件 REV 3.2 不变）  
> 软件平台：Arduino-ESP32，C/C++  
> 文档用途：作为后续 Agent 的硬件事实、驱动实现、烧录调试、集成实验及验收依据。  
> 验证状态：已核对 REV 3.2 接线 CSV 与合宙开发板引脚资料；已在当前实板烧录 MicroPython 并验证时钟串口输出及 D4/D5 引脚低电平。完整电气及联合运行验证尚未完成。
> **当前板 D4、D5 默认常灭。只有用户明确指定做 D4 或 D5 的 LED 实验时，才允许在实验期间点亮指定的灯。**换板或更改 Flash 配置前先核对第 5.1.5 节。
> 重要：文档中的推荐时序、测试次数、功能映射属于实施规范，不代表实测结果。

## 1. 项目范围与硬件事实

系统使用 ESP32-C3 统一管理环境参数采集、红外遥控接收、数码管显示、按键输入及八路 LED 指示。系统仅使用下列五个模块；USB 线、连接线和面包板属于连接/供电辅助材料，不计作新增功能模块。

| 位号 | 硬件名称 | 识别依据及状态 | 电源 | 功能 |
|---|---|---|---|---|
| U1 | LuatOS CORE ESP32-C3 开发板 | 用户实物及32引脚符号，合宙资料 | Type-C USB 5V | 主控、通信、任务调度 |
| U2 | 四路双向 MOSFET 电平转换模块 | 用户正反面照片，LV/HV 与四对信号端，典型 BSS138 类结构；具体 MOSFET 未确认 | LV=3.3V；HV=5V | 不反相地转换数字电平 |
| U3 | TM1638 LED&KEY 模块 | 用户实物，TM1638、8位数码管、8个按键、8个红色LED | 5V | 显示、按键扫描、LED指示 |
| U4 | I²C 温湿度气压模块 | 紫色15×15mm四针双芯片模块，暂按 AHT20 + BMP280 设计；实际芯片需识别 | 3.3V（先确认商品规格） | 温度、湿度、气压及派生参数 |
| U5 | 三线式红外遥控接收器 | 用户实物带金属屏蔽壳；型号、线序和工作电压待确认 | 3.3V（确认支持后） | 接收、解调遥控红外信号 |

**最终硬件范围：** 上表 U1–U5 是本项目唯一的功能模块清单。所有驱动、配置、测试和集成功能均以这五个模块为对象，不增加其他功能器件。U5 的职责为红外接收、解码和本机交互。

### 1.1 设计基准与冲突处理

- 原理图：`ESP32C3_integrated_REV3_2.svg` / `ESP32C3_integrated_REV3_2.png`。
- 连接清单：`ESP32C3_integrated_REV3_2_wiring.csv`（已读取，19 条连接）。本文件第3节逐条复列，单独交给 Agent 也能工作。
- 实物丝印、已确认的模块型号及官方引脚资料优先于示意外形；若与本文件存在冲突，记录差异并停止相关通电/烧录步骤，不擅自更改接线。
- REV 3.2 固定 GPIO0/1/3/4/5/6；后续 Agent 仅从本文件和配套 REV 3.2 接线表读取硬件配置。

## 2. 系统拓扑与供电关系

```mermaid
flowchart LR
    U4[U4 环境传感器] <-->|I2C: GPIO0 SDA / GPIO1 SCL| U1[U1 ESP32-C3]
    U5[U5 红外接收器] -->|GPIO3 IR_OUT| U1
    U1 -->|GPIO4 STB / GPIO5 CLK| U2[U2 3.3V / 5V 电平转换]
    U1 <-->|GPIO6 DIO| U2
    U2 -->|HV1 STB / HV2 CLK| U3[U3 TM1638]
    U2 <-->|HV3 DIO| U3
```

### 2.1 电源分配

| 电源网络 | U1 物理端子 | 负载 | 约束 |
|---|---|---|---|
| 3V3 | 13 | U4 VDD | I²C 上拉也必须属于3.3V域 |
| 3V3 | 18 | U5 VCC | 确认接收器支持3.3V及OUT不超过3.3V |
| 3V3 | 26 | U2 LV | 低压侧参考电源 |
| 5V / VBUS | 16 | U3 VCC | 数码管和LED主要负载 |
| 5V / VBUS | 31 | U2 HV | 高压侧参考电源 |
| GND | 7、14、17、25、32 | 分别连接 U4、U3、U5、U2低压侧、U2高压侧 | 所有模块共地 |

U1 的同名电源端子是同一电源网络的多个物理接入点，并非多路隔离电源。USB VBUS 给5V负载供电，板载稳压电路产生3.3V。禁止短接5V与3.3V，禁止将5V信号直接接入GPIO。推荐采用合格的5V USB电源/数据口，供电能力建议至少1A（不是系统实测电流，也不表示开发板3.3V稳压器能输出1A）。需要烧录及串口日志时必须使用支持数据传输的USB线。

USB供电时不并联另一独立5V/3.3V电源，防止反灌。确认具体开发板稳压器、USB接口和连接线的允许电流；在Wi-Fi开启、数码管高亮等峰值负载下实际测量电压。不同GND端子均须导通；U2虽然有两个GND脚，但不是隔离器。模块本身可能含上拉、去耦元件，本方案不添加外部元件；如已有器件不满足时序或电源要求，应如实报告硬件限制。

## 3. 完整物理连接规范（19根导线）

物理编号指 U1 开发板邮票孔/排针位置编号，**不等于芯片 GPIO 编号**。在用户的二维符号中，左列自上向下 1–16，右列自上向下 17–32。照片从背面拍摄，左右可能镜像，必须根据实物丝印辨认，不能机械地按屏幕左右插线。

| 线号 | 起点 | 终点 | 电气网络 | 方向/推荐颜色 |
|---|---|---|---|---|
| W01 | U1.02 IO00 | U4.SDA | I2C_SDA | 双向/绿 |
| W02 | U1.03 IO01 | U4.SCL | I2C_SCL | 主控时钟，允许从机拉低/黄 |
| W03 | U1.07 GND | U4.GND | GND | 黑 |
| W04 | U1.13 3.3V | U4.VDD | 3V3 | 橙 |
| W05 | U1.17 GND | U5.GND | GND | 黑 |
| W06 | U1.18 3.3V | U5.VCC | 3V3 | 橙 |
| W07 | U5.OUT | U1.20 IO03 | IR_OUT | U5→U1/蓝 |
| W08 | U1.22 IO06 | U2.LV3 | DIO_L | 双向/绿 |
| W09 | U1.25 GND | U2.GND(L) | GND | 黑 |
| W10 | U1.26 3.3V | U2.LV | 3V3 | 橙 |
| W11 | U1.27 IO05 | U2.LV2 | CLK_L | U1→U2/黄 |
| W12 | U1.28 IO04 | U2.LV1 | STB_L | U1→U2/紫 |
| W13 | U1.31 5V | U2.HV | 5V | 红 |
| W14 | U1.32 GND | U2.GND(H) | GND | 黑 |
| W15 | U2.HV3 | U3.DIO | DIO_H | 双向/绿 |
| W16 | U2.HV2 | U3.CLK | CLK_H | U2→U3/黄 |
| W17 | U2.HV1 | U3.STB | STB_H | U2→U3/紫 |
| W18 | U1.16 5V | U3.VCC | 5V | 红 |
| W19 | U1.14 GND | U3.GND | GND | 黑 |

线色为建议，不用于推断实际红外三线定义。U2 LV4/HV4 留空，两者不接电源、不接地、不占用GPIO。

### 3.1 模块端子实物识别

- U2：以用户提供的印有 LV/HV 的背面照片为准，左列从上到下 LV4、LV3、GND、LV、LV2、LV1；右列 HV4、HV3、GND、HV、HV2、HV1。翻到元件面后方向会改变。按标号连接，不按记忆中的常见模块图接线。
- U3：照片中按端子丝印顺序为 DIO、CLK、STB、GND、VCC（旋转后的观看方向可能相反）。尤其不能将 VCC 与 GND 互换。
- U4：商品正面图中四孔从上到下 VDD、SDA、GND、SCL，第三脚是 GND，不是 SCL。
- U5：金属屏蔽壳和灰/白/黑线不足以确认供电、地和输出。必须通过实际器件型号、已核验的接线记录、可靠的引脚图或断电追线确认；不得试错式交换供电脚，也不得用外壳作为唯一地线判断依据。
- 面包板使用时确保 U1 两排端子不落在同一导电排，U2 两侧端子不会被同排孔短接；检查电源轨是否中间断开、模块是否已经焊接排针。TM1638 可放在板外并用杜邦线连接。接触不可靠时停止测试，不通过挤压或手持带电端子维持连接。

### 3.2 U1 全部32个物理端子（逐脚硬件定义）

本表的 P01–P32 是合宙核心板的端子位置编号，不是 ESP32-C3 芯片封装引脚号，也不是 Arduino GPIO 参数。采用本项目二维符号的编号方式：左列 P01–P16，右列 P17–P32，均自上向下。实际背面观看时左右会互换；先以 USB 接口所在端和实物丝印确定方向。

状态解释：`USED` 为当前必需连接；`POWER_UNUSED` 为同名电源空置端；`RESERVED` 为保留不使用；`RESTRICTED` 为受启动、Flash、USB 或板型限制；`NC` 为不得连接。未使用的端子不代表可以由 Agent 自行接线。

| 物理号 | 实物/官方名称（含符号别名） | 芯片 GPIO | 电气属性与功能 | 当前连接/状态 | 使用限制及判定 |
|---:|---|---:|---|---|---|---|
| P01 | GND | — | 公共地，0V | POWER_UNUSED | 可用于断电测地线导通；不是 GPIO0 |
| P02 | IO00 / TX1 / A0 | 0 | 数字双向、ADC1_CH0；可复用 UART1 TX | USED：W01，U4 SDA | 开漏，空闲高；不得同时做串口、ADC、PWM |
| P03 | IO01 / RX1 / A1 | 1 | 数字双向、ADC1_CH1；可复用 UART1 RX | USED：W02，U4 SCL | 开漏时钟，空闲高；不允许强推高或同时开 Serial1 |
| P04 | IO12 / LED | 12 | 板载 LED D4（适用板型）；也属 Flash 信号脚 | RESTRICTED | 当前板默认输出低电平，仅用户指定该灯做 LED 实验时例外（见 5.1.5） |
| P05 | IO18 | 18 | USB D−，可复用数字 IO | RESTRICTED：USB 保留 | 原生 USB 连接时禁止改模式、拉电平或外接模块 |
| P06 | IO19 | 19 | USB D+，可复用数字 IO | RESTRICTED：USB 保留 | 与 P05 一起保留，防止下载/日志/JTAG 中断 |
| P07 | GND | — | 公共地 | USED：W03，U4 GND | 与 P01 等 GND 同网 |
| P08 | RX0 / U0_RX（二维符号误标 TX0） | 20 | UART0 默认接收；数字双向能力 | RESERVED：下载/调试 | 输入数据来自串口 TX；经典款可能接板载 USB 转串口，禁止另一个输出争用 |
| P09 | TX0 / U0_TX（二维符号误标 RX0） | 21 | UART0 默认发送；数字双向能力 | RESERVED：下载/调试 | 可能输出 ROM 启动日志；不能当恒定电平输出 |
| P10 | IO13 / LED | 13 | 板载 LED D5（适用板型）；也属 Flash 信号脚 | RESTRICTED | 当前板默认输出低电平，仅用户指定该灯做 LED 实验时例外（见 5.1.5） |
| P11 | NC | — | 无定义连接 | NC | 不接电源、地或信号，不当作接线中转 |
| P12 | EN / RESET / REST | — | 芯片使能/硬件复位控制 | RESERVED | 低电平复位、高电平释放；不得用作普通 IO，不得接 5V |
| P13 | 3.3V | — | 板上 3V3 电源网络 | USED：W04，U4 VDD | USB 供电时作为受限电源输出，不外加独立电源 |
| P14 | GND | — | 公共地 | USED：W19，U3 GND | TM1638 回流地，与其他模块共地 |
| P15 | PWR / PWB | — | 板级 3.3V 供电控制 | RESERVED | 官方描述高电平有效；本项目悬空，不试验其开关动作，不当 GPIO/电源输出 |
| P16 | +5V / 5V | — | USB VBUS 5V 网络 | USED：W18，U3 VCC | 不与3.3V短接，不用 GPIO 供电替代 |
| P17 | GND | — | 公共地 | USED：W05，U5 GND | 必须先识别 U5 真正地线 |
| P18 | 3.3V | — | 板上 3V3 电源网络 | USED：W06，U5 VCC | U5 支持3.3V且 OUT 电平安全后才连接 |
| P19 | IO02 / SPICK | 2 | ADC1_CH2、SPI2 SCK 复用；启动采样脚 | RESTRICTED | 保持空置；上电/复位不要外部强拉低 |
| P20 | IO03 / SPIMOSI | 3 | ADC1_CH3、SPI2 MOSI 复用、数字双向 | USED：W07，U5 OUT | 仅输入；低有效为预期，禁止输出、ADC/PWM、SPI 占用 |
| P21 | IO10 / SPIMISO | 10 | 数字双向、SPI2 MISO 复用 | RESERVED | 芯片支持复用，不是模拟输入；当前保持空置 |
| P22 | IO06 | 6 | 数字双向，可路由外设信号 | USED：W08，U2 LV3 → U3 DIO | 写阶段拉低/释放，读阶段高阻或开漏释放；禁止推挽高与从机争用 |
| P23 | IO07 / SPICS | 7 | 数字双向、SPI2 CS 复用 | RESERVED | 通用候选 IO，但本项目未连接、不主动翻转 |
| P24 | IO11 / PB_11 | 11 | VDD_SPI，特定条件可作为数字 IO | RESTRICTED | 不设置模式，不烧写 eFuse；默认不是可用扩展 GPIO |
| P25 | GND | — | 公共地 | USED：W09，U2 GND(L) | U2 非隔离型，两侧 GND 同网 |
| P26 | 3.3V | — | 板上 3V3 电源网络 | USED：W10，U2 LV | 低压侧上拉参考，不得接 HV |
| P27 | IO05 / SCL | 5 | 数字双向；ADC2_CH0（受芯片限制） | USED：W11，U2 LV2 → U3 CLK | TM时钟，建议开漏低速；不是当前 I²C SCL；不调用 ADC2 |
| P28 | IO04 / SDA / A4 | 4 | 数字双向、ADC1_CH4 | USED：W12，U2 LV1 → U3 STB | 低电平选通，空闲释放为高；不是当前 I²C SDA |
| P29 | IO08 | 8 | 数字双向，启动采样脚 | RESTRICTED | 保持空置；避免上电下拉，尤其不能与 GPIO9 同时为低 |
| P30 | IO09 / BOOT | 9 | 启动采样脚、板载 BOOT 键 | RESTRICTED | 按键低有效；正常启动保持高；只按烧录流程操作 |
| P31 | +5V / 5V | — | USB VBUS 5V 网络 | USED：W13，U2 HV | 高压侧上拉参考，不能进入 LV/GPIO |
| P32 | GND | — | 公共地 | USED：W14，U2 GND(H) | 与 P25 同地，非隔离电源地 |

**端子名称冲突的处理：** 用户背面照片中 UART 两脚按本编号为 P08=RX0、P09=TX0；合宙官方端子表也为 P08=U0_RX(GPIO20)、P09=U0_TX(GPIO21)。项目二维符号的 TX0/RX0 次序与两者不同。当前两脚未接线，因此无需改变现有19线原理图；若后续维护EDA符号，应纠正这两个未使用脚的文字。P12 的 EN/REST 与官方 RESET 均指复位控制；P15 的 PWR/PWB 名称按实物与官方资料对照，当前不连接。

### 3.3 芯片 GPIO0–GPIO21 按编号查询（含未引出的 GPIO）

以下为芯片能力与本板实际资源的交叉索引。数字 GPIO 不自带统一的高/低有效含义，具体由外设或应用决定。ADC、UART、SPI、USB 是复用能力，不代表可以同时在一个端子上使用。

| 芯片编号 | U1 端子 | 芯片/板级主要能力 | 当前资源分级 | 本项目初始化及禁止项 |
|---:|---|---|---|---|
| GPIO0 | P02 | ADC1_CH0、RTC IO、UART1 TX（板级推荐复用） | ACTIVE | Wire SDA；禁止 Serial1 TX、ADC 或其它 GPIO 驱动 |
| GPIO1 | P03 | ADC1_CH1、RTC IO、UART1 RX（板级推荐复用） | ACTIVE | Wire SCL；禁止 Serial1 RX、ADC 或其它 GPIO 驱动 |
| GPIO2 | P19 | ADC1_CH2、RTC IO、SPI2 SCK、strapping | BOOT_RESERVED | 不配置；不要影响复位采样 |
| GPIO3 | P20 | ADC1_CH3、RTC IO、SPI2 MOSI | ACTIVE | IR 接收 INPUT；禁止输出 |
| GPIO4 | P28 | ADC1_CH4、RTC IO、板级 SDA 复用 | ACTIVE | TM STB，开漏释放高；禁止默认 I²C、ADC、外部 JTAG |
| GPIO5 | P27 | ADC2_CH0、RTC IO、板级 SCL 复用 | ACTIVE | TM CLK，开漏释放高；禁止默认 I²C、ADC2、外部 JTAG |
| GPIO6 | P22 | 数字 IO、外设矩阵、外部 JTAG 复用 | ACTIVE | TM DIO，开漏/输入；禁止 SPI 或调试复用抢占 |
| GPIO7 | P23 | 数字 IO、SPI2 CS 复用、外部 JTAG 复用 | SPARE_UNASSIGNED | 空置；候选能力不代表许可使用 |
| GPIO8 | P29 | 数字 IO、strapping、启动日志相关 | BOOT_RESERVED | 不配置，尤其不下拉 |
| GPIO9 | P30 | 数字 IO、strapping、BOOT 按键 | BOOT_RESERVED | 不配置；不将 BOOT 作为应用按键 |
| GPIO10 | P21 | 数字 IO、SPI2 MISO 复用 | SPARE_UNASSIGNED | 空置；不作为模拟输入 |
| GPIO11 | P24 | VDD_SPI/条件式 GPIO | FLASH_RESERVED | 不访问，不更改 eFuse |
| GPIO12 | P04 | SPIHD、特定外置 DIO Flash 板的板载 LED D4 | FLASH_CONDITIONAL | 当前板默认输出低电平，仅用户指定该灯做 LED 实验时例外（见 5.1.5） |
| GPIO13 | P10 | SPIWP、特定外置 DIO Flash 板的板载 LED D5 | FLASH_CONDITIONAL | 当前板默认输出低电平，仅用户指定该灯做 LED 实验时例外（见 5.1.5） |
| GPIO14 | 未引出 | Flash CS0（片选） | FLASH_RESERVED | 禁止应用层访问 |
| GPIO15 | 未引出 | Flash CLK（时钟） | FLASH_RESERVED | 禁止应用层访问 |
| GPIO16 | 未引出 | Flash D0（SPID） | FLASH_RESERVED | 禁止应用层访问 |
| GPIO17 | 未引出 | Flash D1（SPIQ） | FLASH_RESERVED | 禁止应用层访问 |
| GPIO18 | P05 | 原生 USB D− | USB_RESERVED | 不改变模式、电平或复用 |
| GPIO19 | P06 | 原生 USB D+ | USB_RESERVED | 同上 |
| GPIO20 | P08 | UART0 RX | DEBUG_RESERVED | 保留 UART0，经典款连接板载串口桥 |
| GPIO21 | P09 | UART0 TX | DEBUG_RESERVED | 保留 UART0，可能发送启动信息 |

当前应用层只拥有 GPIO0、1、3、4、5、6 六个信号端。未分配的 GPIO7 和 GPIO10 是较常规的数字 IO 候选，但本项目保持最终设备与接线冻结，不启用它们。GPIO14–17 虽有芯片编号，却没有本板独立可用的外部端子；不能把“32个板级端子”理解为32个 GPIO，更不存在 Arduino GPIO26/27/28 对应 P26/P27/P28 的规则。

资料依据：第12节合宙核心板说明、乐鑫 GPIO & RTC GPIO、ESP32-C3 数据手册和硬件设计指南。当前连接状态来自本项目19线清单，不是芯片手册的默认功能表。

## 4. 电平有效性与信号方向总表

“低有效/高有效”仅适用于特定信号或控制条件，不是整个模块统一的属性。时钟、总线数据、电源必须分开描述。

| 模块/接口 | ESP32 GPIO | 方向（相对U1） | 空闲电平/状态 | 有效条件 | 软件设置 |
|---|---:|---|---|---|---|
| U4 SDA | 0 | 双向 | 高（上拉） | 0为拉低、1为释放；ACK为低；START/STOP由SDA变化与SCL共同决定 | I²C开漏，由Wire控制 |
| U4 SCL | 1 | 时钟，允许双向开漏 | 高（上拉） | 时钟边沿及高低周期；不是高/低使能 | Wire，100kHz |
| U5 OUT | 3 | 输入 | 典型为高，需实测 | 典型接收载波包络时输出低脉冲（低有效），型号未证实 | INPUT；禁止驱动 |
| U2 LV1 / U3 STB | 4 | 输出 | 高（两侧各自上拉） | 低电平选通，下降沿开始；上升沿结束 | 建议开漏或经验证的低速驱动 |
| U2 LV2 / U3 CLK | 5 | 输出 | 推荐帧间高 | 写入时上升沿采样，读出时下降沿更新 | 低速时钟；建议开漏 |
| U2 LV3 / U3 DIO | 6 | 双向 | 释放后由上拉保持高 | 串行位0/1；写入及读取方向按协议切换 | 开漏/输入释放，严禁读期间推挽高 |
| U2 LV/HV/GND | — | 电源 | 3.3V/5V/0V | 无使能端，无反相 | 禁止作为GPIO |
| U3 S1–S8 | — | 经TM1638扫描输入 | 未按下 | 常见库返回置位表示按下（逻辑1有效），须校验实际映射 | 位掩码+去抖 |
| U3 LED1–8 | — | 经TM1638寄存器输出 | 初始化为灭 | 软件通常1点亮、0熄灭，须校验板型 | 不直接digitalWrite |
| U3 数码管 | — | 经TM1638扫描输出 | 初始化清屏 | 标准段码位1点亮相应段；通过板型测试确认 | 字符/段码缓冲 |

U1 GPIO输出为3.3V逻辑。低压侧逻辑高约3.3V，高压侧逻辑高约5V。U2传递低电平或释放高电平，不会将低有效信号变成高有效。

## 5. 模块驱动规范

### 5.1 U1：ESP32-C3 主控

职责：电源分配、驱动初始化、任务调度、错误管理、串口日志、可选Wi-Fi/BLE。默认不启用网络，以排除干扰；联网扩展不得修改本版引脚。GPIO0/1已用于I²C，不得再开启映射到这两个脚的UART1；IO04/05虽然丝印为SDA/SCL，已被TM1638占用，不得调用无参数`Wire.begin()`而让默认I²C占用它们。

环境配置：使用 Arduino IDE、Arduino CLI 或 PlatformIO 中与实际 ESP32-C3 板型匹配的目标。优先识别板型、USB路径、Flash容量及已安装工具链。合宙常见4MB版本使用DIO Flash模式，具体参数须核对实物。简约款原生USB按实际设置USB CDC；经典款USB转串口按实际驱动和串口识别。不要假设端口固定为COM3或/dev/ttyUSB0。


#### 5.1.1 主控型号、硬件资源与实际板型

本项目主控是用户照片中的蓝色 LuatOS CORE ESP32-C3 核心板（双列各16个邮票孔/端子），不是通用 ESP32 双核开发板。板上 LuatOS 标识描述硬件来源；本项目采用 Arduino-ESP32 固件，不要求运行 Lua。用户照片主要为背面，具体芯片丝印、Flash 型号、是否存在 USB 转串口芯片尚未实地核验。不得仅凭 PCB 颜色或板号确定配置。

| 资源 | 芯片/板级参考 | 对当前集成系统的意义 |
|---|---|---|
| CPU | 单核 32位 RISC-V，最高160MHz | 所有驱动、Wi-Fi任务和应用共享计算资源；无 Core 1 |
| 内部存储 | 384KB ROM、400KB SRAM（含缓存占用）、8KB RTC SRAM | SRAM 总容量不等于可用堆；长红外帧、队列和日志要有内存上限 |
| Flash | 合宙常见板型4MB，实际容量以读取结果为准 | 保存固件与可选 NVS 参数；分区表必须匹配真实容量 |
| 无线 | 2.4GHz 802.11b/g/n，Bluetooth LE 5 | 可选联网或 BLE；无5GHz Wi-Fi和经典蓝牙 SPP；基础实验默认不开启 |
| I²C | 一个硬件控制器 | U4 的两个候选芯片共享 SDA/SCL，地址不同；不额外创建第二条硬件总线 |
| UART | UART0、UART1 | UART0 留作下载/日志；GPIO0/1 已被 I²C 使用，不启用默认 UART1 |
| SPI | Flash 控制器与通用 SPI2 分开 | Flash 专用脚不可抢占；本项目 TM1638 不是标准 SPI，不启动默认 SPI 接口 |
| ADC | ADC1 五个通道；GPIO5 对应 ADC2 单通道但有硬件/驱动限制 | 当前传感器为数字 I²C，不调用 analogRead；不把 3.3V 当 ADC 满量程 |
| LED PWM | 芯片 LEDC 最多6通道、4个低速定时器；板厂资料给出4路PWM用法 | 当前不分配 LEDC；TM1638 亮度由其内部命令控制，不在 GPIO4/5/6 上做 PWM |
| RMT、定时器 | 硬件脉冲与计时资源 | 可供适配驱动使用；Arduino-IRremote 的实际采样方式取决于安装版本，不能假定一定使用 RMT |
| USB Serial/JTAG | ESP32-C3 原生 USB 固定复用 GPIO18/19 | 简约款可直接下载/CDC；不是通用 USB OTG，不支持以软件直接变成 USB Host/HID 键盘 |
| 电源/复位/按键 | 5V、3V3、公共地、EN、PWB、BOOT | 统一 USB 供电；遵循板级复位与启动要求 |

板厂对经典款、简约款的区分影响 USB 下载配置，板上有无外置 Flash 则影响 GPIO11/12/13。应分别检查这两个维度，不能从 USB 枚举类型推断 Flash 接法。以上芯片规格和板级约束来自第12节资料，实际运行资源需用诊断固件记录。

#### 5.1.2 引脚复用与资源所有权：避免 Agent 误配置

IO MUX 负责固定复用功能，GPIO Matrix 允许将不少数字外设信号映射到其它 GPIO。因此丝印 SDA/SCL、TX1/RX1、SPICK 等表示推荐/可选用途，不是强制连接，也不是额外的独立引脚。本系统将 GPIO0/1 映射至 I²C，而 GPIO4/5/6 归 TM1638 使用，GPIO3 只用于 IR 输入。

| 外设/API | 本项目允许行为 | 必须避免的默认行为 |
|---|---|---|
| Wire | `Wire.begin(Board::I2C_SDA, Board::I2C_SCL, Board::I2C_FREQ)` | `Wire.begin()` 使用板型默认引脚；传感器库二次初始化时将总线改回4/5 |
| UART0 / Serial | 按实际 USB 类型选择日志通道，保持已确认配置 | 将 Serial 日志端口强行绑定到 GPIO0/1；误用 P08/P09 的 EDA 标签 |
| UART1 / Serial1 | 默认不初始化 | `Serial1.begin(...)` 隐式占用 GPIO0/1 或其它已分配脚 |
| SPI | 当前不初始化通用 SPI2 | 使用板级 SPI 默认脚覆盖 GPIO3 或其它信号；误将 TM1638 当全双工 SPI |
| LEDC / analogWrite | 当前不启用 | 将 TM 的 STB/CLK/DIO、I²C 或 IR 脚复用为 PWM |
| ADC | 当前不启用 | `analogRead()` 将正在通信的数字 GPIO 重新配置成模拟输入 |
| IRremote | GPIO3，反馈 LED 关闭 | 自动将反馈 LED 设为某个未经核验的板载 GPIO |
| JTAG | 保留原生 USB 路径（若适用） | 启用外部 GPIO4–7 JTAG 映射而抢占 TM 端子 |
| 休眠 | 默认持续运行，保持采集和红外接收 | 为省电直接进入 deep sleep 使常驻任务停止；修改 RTC 保持状态导致重启通信异常 |
| 其它 GPIO | 默认无应用层操作 | 全 GPIO 扫描翻转、把所有未连接脚统一设 OUTPUT、批量拉低、调用 GPIO11 或 Flash 脚 |

对驱动库必须审核其 `begin()`、构造函数、默认引脚、反馈 LED、底层 GPIO 读写和中断/计时器资源。驱动内部的隐式配置同样算作 GPIO 占用。代码审查、运行期状态与波形证据三者要一致；不能只靠 `#define` 就宣称没有复用冲突。

#### 5.1.3 GPIO 电气模型与高/低有效逻辑

本项目统一使用 3.3V 数字电平域。高有效表示信号为逻辑1时触发规定动作，低有效表示逻辑0时触发规定动作；高/低有效不是 GPIO 的永久属性。除电源、特殊功能和当前受限脚之外，芯片通用数字 IO 可配置为输入、输出、上拉、下拉、开漏等。实际必须按单个信号选取模式。

| 模式/概念 | 电气行为 | 适用或禁止情况 |
|---|---|---|
| `INPUT` | 高阻读电平，不主动驱动 | U5 OUT；无输出或上拉时可能浮动，不应将随机读数解释成红外信号 |
| `INPUT_PULLUP` | 输入加内部弱上拉 | 仅在接收器资料允许且确有需要时使用；不能替代所需外部上拉 |
| `INPUT_PULLDOWN` | 输入加内部弱下拉 | 当前不默认启用；I²C、TM 和预期空闲高的 IR 都不能用作随意排错手段 |
| `OUTPUT` | 推挽主动驱动高/低 | 只允许在确认接口不会争用时使用；TM DIO 读取禁止推挽输出 |
| `OUTPUT_OPEN_DRAIN` | 写 LOW 主动拉低，写 HIGH 释放；高由上拉形成 | 建议用于 TM；GPIO6 读回时确保输入路径启用，或明确切换 INPUT |
| GPIO Matrix 外设 | 由外设驱动控制方向、时序 | Wire 管理 SDA/SCL，不再由其它代码手动切换 |
| 高阻/释放 | 不是强制逻辑高 | 必须有正确电压域的上拉，且有足够的上升时间 |

乐鑫数据手册直流特性给出的输入判定界限为 VIL ≤ 0.25×VDD、VIH ≥ 0.75×VDD。以 3.3V 名义供电计算，低电平上限约0.825V，高电平下限约2.475V；两者之间不能作为保证可识别的稳定逻辑区。正常设计应让低电平接近0V、高电平接近3.3V，而非贴着门限工作。内部弱上拉/下拉典型约45kΩ，仅是偏置，不适合作为任意线长及速率下的唯一总线上拉。

- GPIO 不是5V容忍端口。U2 高压侧与 U3 的 5V 信号绝不直接接 U1；也不使用 GPIO 当电源引脚或承载显示模块电流。
- 数据手册特定驱动强度、温度及输出电压条件下的源/灌电流特性，不等于可以任意长期取电的电流额定值；本系统 GPIO 仅承担逻辑信号及上拉电阻电流。
- 若 U2 两侧上拉均为10kΩ，理想估算某通道被拉低时两侧上拉电流合计约 (3.3+5)/10000 = 0.83mA。此值只是典型电路估算，实际受并联上拉、板型及低电平压降影响。用它评估逻辑负载，而非据此确认硬件已通过。
- I²C 上拉假设为4.7kΩ时，每根线拉低电流约3.3/4700 = 0.70mA，实际电阻连接仍须核验。禁止使用5V上拉，禁止用推挽高电平强行克服总线被拉低故障。
- ADC 输入量程由衰减、校准及芯片型号决定，与数字 IO 安全电压是两件事；ADC2 受 ESP32-C3 勘误限制，不作为本系统的可靠采样资源。芯片内部温度传感器反映芯片温度，不能替代 U4 的环境温度。

#### 5.1.4 当前六个 GPIO 的初始化、运行及故障状态

这里的“初始化”指固件主动接管之后的目标电气状态；不是 ROM、Bootloader、复位瞬间的保证状态。Agent 不得假定程序启动前引脚已经按应用配置工作。

| GPIO | 模块/线号 | 上电预检后的软件接管 | 正常运行 | 故障时的安全处理 |
|---:|---|---|---|---|
| 0 | U4 SDA/W01 | 由 Wire 初始化开漏，不主动输出高 | 空闲高；主从交替拉低，ACK=0 | 报告 NACK/超时；释放总线，不抢占其它 IO |
| 1 | U4 SCL/W02 | 由 Wire 初始化开漏时钟 | 空闲高；先以100kHz运行 | 检查 SCL 卡低、超时与上拉；受控重试 |
| 3 | U5 OUT/W07 | INPUT，无默认下拉；U5未确认时不启用解码 | 预期空闲高，有红外包络时低脉冲 | 停止对应接收任务；保持输入，不反向驱动 |
| 4 | STB/W12/W17 | 确认供电后释放高 | STB低时事务有效，结束释放高 | 终止本次帧，释放STB；错误记录，重新同步 |
| 5 | CLK/W11/W16 | 确认供电后释放高 | 低速时钟；写入上升沿采样 | 结束事务后释放CLK；不通过任意加速解决故障 |
| 6 | DIO/W08/W15 | 确认供电后释放高 | 写时拉低/释放；读时输入或开漏释放 | 停止传输，释放DIO；排查争用与反向通道 |

TM 驱动初始化应先设置为输入/高阻，再预置输出锁存器为1、启用所需开漏模式，使 STB 不产生不必要的低脉冲。使用 Arduino API 时需结合实际核心版本检查 `digitalWrite` 在输入模式下是否更新输出锁存器；可采用 ESP-IDF 的 `gpio_set_level` 配合显式配置以实现已验证的顺序。没有确认 U2 LV/HV 正常时不启动 TM 总线操作。软件停止驱动不能替代物理断电。

仅在调试时捕获空闲状态，I²C 操作完成后才能检查其静态电平；不能把正常低脉冲当成故障。遇到总线卡低，可通过已有 Wire 驱动的超时与重新初始化进行有限恢复。若要实施手动 I²C 恢复时钟（最多9个脉冲等），须先结束/暂停 Wire 并独占 GPIO0/1，确认设备供电和电气状态正常，严格开漏释放，恢复后重新初始化总线；不允许无界恢复循环。若低电平持续或怀疑短路，停止相关功能并现场排查。

#### 5.1.5 BOOT、RESET、Flash 与板载 LED

- GPIO2、GPIO8、GPIO9 属于启动采样相关脚，需在复位释放阶段保持正确组合。GPIO9 正常启动应为高；进入 USB/UART 下载模式时 GPIO9 低、GPIO8 高，GPIO2 建议为高。GPIO2 不是普通下载模式的独立决定条件，但仍须保留。ESP32-C3 的 GPIO0 不是这里的 BOOT 脚，不得套用其它 ESP32 型号的 GPIO0 下载规则。
- BOOT 键连接 GPIO9，按下为低。RST/EN 为低复位、高释放。BOOT 在应用运行期间单独按下不必然进入 ROM 下载模式；需要复位时采样相应电平。正常运行时不要将 BOOT 用作应用按键，应用按键由 U3 提供。
- PWB/PWR 属板级供电控制；保持未接，禁止在未知板型上试拉高或拉低。EN 不是电源输出，不能向它连接负载。
- 经典/简约款若为官方描述的外置 Flash DIO 方案，GPIO12/13 可连板载 LED；官方 LED D4→GPIO12、D5→GPIO13，逻辑 HIGH 点亮。此能力有条件：实际外置 Flash 布线、DIO 模式、芯片型号及 eFuse/引脚占用状态必须全部确认。未知板型、QIO 或引脚占用不明时禁止操作这两个引脚。
- GPIO11 通常承担 VDD_SPI 功能；即使厂商提供条件式复用方法，也不执行不可逆 eFuse 解锁。本项目无需 GPIO11，不读写其 GPIO 配置。
- GPIO14–17 为 Flash 专用，不能因“未接外部模块”而重新配置。QIO 模式可能占用 GPIO12/13；封装内 Flash 型号也可能不支持把这些脚用作板载 LED。禁止盲目修改 Flash mode、频率、容量与分区表。

**当前实板的 D4/D5 默认常灭与专项实验例外（2026-12-16）**

TM1638 时钟实验中，程序未配置 GPIO12/13 时，现场观察到 D4、D5 微亮。当前合宙 ESP32-C3（v0.4，外置 4 MB Flash）已核对 DIO 固件及 eFuse 引脚映射。执行下列配置后，两路逻辑电平均读回 0，串口时间继续递增。未独立测量发光强度。

- 每次实验都要在启动早期将两脚配置为推挽输出，初值为低。普通实验中持续保持低电平，禁止用作状态灯、心跳或库反馈灯，避免后续初始化将其改为输入或启用上拉。
- 只有用户明确指定做 D4、D5 中一盏或两盏灯的 LED 实验时，才允许按实验要求驱动指定的灯。仅指定 D4 时，D5 保持熄灭，反之亦然。实验结束或中止时恢复两脚低电平。TM1638 模块的 LED 实验不触发此例外。
- MicroPython 必须保留 [boot.py](boot.py)。擦除或更换固件后重新部署，单独复制 main.py 会漏掉熄灯配置。当前实现如下。

```python
from machine import Pin
d4 = Pin(12, Pin.OUT | Pin.IN, pull=None, value=0)
d5 = Pin(13, Pin.OUT | Pin.IN, pull=None, value=0)
```

- Arduino 和 ESP-IDF 实验须在 setup() 或 app_main() 开头完成等效配置，早于串口等待和外设初始化。更换板卡或固件时重新核对 Flash 接法及模式。
- 上电或复位至程序接管 GPIO 之前，软件无法保证完全无光。若此时短闪，单独记录时段并评估硬件方案，不得直接判定全程常灭。

手动进入下载模式（仅在自动下载失败且实际板型确认后）：保持模块接线不变、先确认无短路，按住板载 BOOT，短按并释放 RST，再释放 BOOT；确认设备枚举/下载日志后烧录。结束后松开 BOOT，按 RST 重新进入正常启动，必要时重新识别端口。不要将 GPIO0、GPIO2 或 GPIO8 盲目接地进行下载。

#### 5.1.6 Arduino 工具链与 USB/串口选择

| 检查对象 | 识别方法 | 配置原则 |
|---|---|---|
| 开发板 USB 版本 | 观察正面是否有 CH343 等桥接芯片，结合 USB VID/PID、设备管理器或 `lsusb` | 经典款按板载桥接器驱动与 UART0 下载；简约款按原生 USB Serial/JTAG 下载 |
| Arduino 目标 | `arduino-cli board list`、`board listall esp32`、`board details`，或查看 PlatformIO 已有板定义 | 使用确切 FQBN/board；若无该板专用项，可评估 `ESP32C3 Dev Module`，不能直接认定其默认参数正确 |
| USB CDC | 核验构建选项和端口类型 | 原生 USB 日志可启用 USB CDC On Boot；经典款用 UART0 日志时通常不启用该选项，具体以实际板与核心版本验证 |
| Flash | 下载工具读取 chip/flash 信息，检查板厂 DIO 说明 | 常见外置4MB DIO 仅为候选；分区、模式、频率与真实硬件一致 |
| 串口 | Windows COM号、Linux `/dev/ttyACM*` 或 `/dev/ttyUSB*` 等；实际以枚举为准 | 下载及日志端口可能在复位后变化；不要硬编码 COM3 |
| 波特率 | UART 日志默认115200 | USB CDC 虚拟串口与硬件UART的波特率机制不同；上传速率与日志速率分别设置 |
| 软件版本 | 查询核心、Arduino CLI、esptool、各库实际版本 | 固化成功版本；不混用 Arduino-ESP32 2.x/3.x 外设 API |

禁止上传到未经识别的设备、盲目整片擦除、关闭安全配置或更改 eFuse。只读芯片/Flash识别命令须依据当前安装的 esptool 帮助使用（不同版本命令命名可能不同）。已有项目、NVS配置和其他固件数据应尽可能保留。不要因串口未出现而用 GPIO18/19 作为测试输出。

#### 5.1.7 U1 最小诊断固件（独立测试目标，不是完整集成代码）

当前板编译时须定义 `LUATOS_C3_DIO_LEDS` 以执行熄灯配置。以下示例用于先证明芯片、USB/串口及运行稳定性，**不驱动任何外部 GPIO**。可将其保存为独立 Arduino sketch；第一次运行宜先断电并按第8节要求分阶段接入模块。示例基于 Arduino-ESP32 常用 API，需在实际安装版本编译，不是已经烧录验证的程序。

```cpp
#include <Arduino.h>
#include <esp_system.h>
#include <esp_chip_info.h>

uint32_t lastReport = 0;

void setup() {
  // 仅在按 5.1.5 核验的当前板上定义 LUATOS_C3_DIO_LEDS。
#ifdef LUATOS_C3_DIO_LEDS
  for (int pin : {12, 13}) {
    pinMode(pin, OUTPUT);
    digitalWrite(pin, LOW);
  }
#endif
  Serial.begin(115200);
  const uint32_t start = millis();
  while (!Serial && (uint32_t)(millis() - start) < 1500) {
    delay(10);  // 有界等待，不依赖电脑打开串口才能启动
  }
  esp_chip_info_t info{};
  esp_chip_info(&info);
  Serial.printf("chip=%s revision=%u cores=%u cpu_mhz=%u\n",
                ESP.getChipModel(), (unsigned)info.revision,
                (unsigned)info.cores, (unsigned)ESP.getCpuFreqMHz());
  Serial.printf("flash_bytes=%lu heap_bytes=%lu reset_reason=%d\n",
                (unsigned long)ESP.getFlashChipSize(),
                (unsigned long)ESP.getFreeHeap(), (int)esp_reset_reason());
}

void loop() {
  const uint32_t now = millis();
  if ((uint32_t)(now - lastReport) >= 2000) {
    lastReport = now;
    Serial.printf("uptime_ms=%lu heap=%lu min_heap=%lu\n",
                  (unsigned long)now, (unsigned long)ESP.getFreeHeap(),
                  (unsigned long)ESP.getMinFreeHeap());
  }
  delay(1);
}
```

验收：读取到 ESP32-C3、单核、实际 Flash 容量和复位原因；连续日志时间递增且无意外重启。CPU 频率、Flash 容量及 heap 以实测为准，不能要求每次读数等于芯片理论资源。该诊断不验证 U2/U3/U4/U5，也不证明各 GPIO 电气正常。

#### 5.1.8 U1 运行期资源、复位与故障诊断

主控是单核；中断可以打断普通任务，FreeRTOS 的多个任务仍共享同一 CPU。IR 捕获不能被长时间禁止中断、连续 I²C 轮询或串口打印阻塞。避免无限等待 USB 连接；传感器初始化失败后仍应保留 TM1638 和 IR 功能。所有诊断日志要记录 GPIO 所有者、初始化成功/失败、固件版本、复位原因、运行时间和最小堆。对于支持 `gpio_dump_io_configuration()` 的实际 ESP-IDF/Arduino 核心，可只读导出 GPIO0/1/3/4/5/6 的复用、输入输出和上拉状态；旧版本没有该 API 时保留其它可用检查方法，不为此改动所有引脚。

启动/供电问题优先处理：断电核对 5V 与3.3V、共地和 W01–W19；确认 GPIO2/8/9 没有外接负载；再判断是否误进下载模式、Flash配置错误、USB路径不匹配、brownout、看门狗或程序崩溃。若出现 brownout，应检查 USB、稳压器、连接和负载，不关闭欠压保护掩盖问题。初次全模块启动用低显示亮度，Wi-Fi/BLE 保持关闭；通过基础验收后再测试无线启用情况下的峰值供电及任务延迟。

推荐主控日志字段：`chip_model`、`chip_revision`、`cores`、`cpu_mhz`、`flash_bytes`、`flash_mode`（能可靠查询时）、`reset_reason`、`heap_free`、`heap_min`、`usb_transport`、`firmware_version`、`gpio_owners`。未取得的数据使用 `null` 或 `NOT_TESTED`，不能填典型值冒充实测。保留串口日志与构建参数关联，帮助后续 Agent 不依赖特定电脑或历史对话复现实验。


### 5.2 U2：四路双向电平转换模块

此模块由硬件自动转换，不需要Arduino库，无方向选择寄存器。典型四路 MOSFET 电路每侧有约10kΩ上拉，实际阻值与型号需检查（照片`103`通常代表10kΩ）。LV和HV供电必须同时存在且共地。

通道冻结：CH1=STB、CH2=CLK、CH3=DIO、CH4未接。MOSFET方案尤其适合开漏信号；上升沿速度受上拉和线电容限制，不保证高速推挽串行信号能够可靠转换。因此TM1638先以低速运行，必要时由Agent编写开漏位操作驱动。不要以加快CLK作为排错手段。

验证方法：接线并确认电源后，让GPIO4/5以低频交替拉低/释放，测量两侧逻辑是否一致；释放后LV侧约3.3V、HV侧约5V。随后用真实TM1638读按键验证CH3反向路径。不能只看LED亮就判定双向转换通过。若高电平回升过慢、读键错误或出现总线争用，先缩短线、降低速率、检查上拉和程序方向，必要时报告模块兼容性限制。

### 5.3 U3：TM1638 数码管、按键和LED

#### 硬件与协议

该模块为TM1638常见8位8键8LED型（Model 1 类），不应选16键或双色LED板的驱动。接口是STB/CLK/DIO三线半双工同步串行接口，不是I²C、UART或需要MISO/MOSI分开的标准SPI。

- STB=HIGH时不选通；拉低后发送命令，完整事务结束后拉高。不同命令的帧边界按数据手册处理。
- LSB先行（最低有效位先传）。写入DIO在CLK上升沿之前稳定；读出由TM1638在下降沿更新，等待稳定后在高电平期间采样。
- 读取键值时，发送读键指令后必须释放DIO，TM1638通过开漏输出返回数据。不能一边推挽输出高一边读取低电平。
- 数据手册常用命令：`0x40` 自动地址递增写，`0x44` 固定地址写，`0x42` 读取按键，`0xC0` 至 `0xCF` 显示RAM地址，`0x80` 显示关闭，`0x88 | brightness` 显示开启（brightness=0..7）。读键最多4字节；不得将显示RAM的16字节长度误用于读键。
- 对常见LED&KEY板，显示RAM偶数地址为8位段码，奇数地址用于对应指示LED。具体位序、小数点和LED位掩码必须由实物逐位测试确认，不能将其当作任何板型都成立的事实。

#### 首选驱动与时序兜底

可先评估 `TM1638plus` Model 1 类（构造参数通常为 STB、CLK、DIO、high_freq）。`high_freq=true` 用于较快MCU的软件时序适配，**不是提升总线频率的要求**。实际使用前检查已安装版本源代码，尤其是读键阶段DIO是否及时切换成输入、读写边沿和延时是否符合此转换模块要求。

若第三方库不能控制写入速度或读取不稳定，编写本地低速驱动 `Tm1638Driver`：

1. STB/CLK/DIO都可使用ESP32的 `OUTPUT_OPEN_DRAIN`；先配置为高阻或释放，依靠已确认的模块上拉建立空闲高电平。GPIO写HIGH表示释放开漏，不表示强推高；读DIO时应确保输入路径已启用，或显式切换为INPUT。
2. 建议起始CLK半周期20µs（约25kHz或更低，实际取决于函数开销），STB事务间隔和DIO读写切换等待至少20µs；数值为保守调试设置，不是芯片的最大能力。
3. 每位写入：CLK拉低 → DIO设置/释放 → 延时 → CLK释放为高 → 延时；8位LSB先行。
4. 读键：STB拉低 → 写`0x42` → 释放DIO（切为INPUT或开漏HIGH）→ 等待20µs → 每位CLK低、等待、CLK高、等待、采样DIO → 共读4字节 → STB拉高。读取期间保持DIO释放。
5. 更新显示：发送`0x40`并结束该事务；新事务发送`0xC0`及16字节显示缓冲；新事务发送`0x88 | brightness`。也可按固定地址模式局部更新，避免不必要的整屏刷新。
6. 初始化清空8位显示与8个LED，亮度先设0或1，逐位测试后再提高。由TM1638内部扫描驱动持续刷新，主控无需每毫秒重写。
7. 避免在整段总线传输期间关闭中断，以免影响IR采样。若采用自定义驱动，单一驱动实例独占三个GPIO，防止任务之间的STB事务交错。

键值映射需单独记录 `S1..S8 -> raw[4] -> logical mask`。库如果提供 `readButtons()`，先逐键建立实际掩码，再定义应用层bit0..7。按键建议每25ms采样、连续稳定约30–50ms后生成按下/释放事件；长按可选，不重复触发单次命令。

### 5.4 U4：I²C 环境传感器

#### 型号识别优先于驱动初始化

照片及商品参数支持AHT系列温湿度芯片与BMP系列气压芯片组合的推测，但不能据此确认精确型号。初次运行先扫描7位I²C地址，再识别芯片：

| 候选芯片 | 地址/识别方式 | 驱动选择 |
|---|---|---|
| AHT20（待确认） | 通常0x38；结合丝印、状态和读数识别；同地址不能单独证明是AHT20 | Adafruit AHTX0（确认兼容） |
| BMP280（待确认） | 0x76或0x77；寄存器0xD0常见芯片ID 0x58 | Adafruit BMP280 Library |


BMP280只测温度和气压，湿度来自AHT芯片；不要用BMP280库伪造湿度。若实际地址或芯片ID与预期不符，暂停对应驱动初始化，核实当前 U4 实物型号后再选择匹配驱动；不更换模块。禁止把I²C的8位读写地址0x70/0x71误当作Wire使用的7位地址0x38。

#### 总线与电气

GPIO0=SDA，GPIO1=SCL，均为开漏。`Wire.begin(0, 1, 100000)`；推荐设置合理的总线超时（例如50ms，依据实际Arduino-ESP32 API）。模块照片中两个`472`电阻通常代表4.7kΩ，疑似I²C上拉；必须确认它们连接到3.3V和相应信号端。确认后不增加外部上拉，不经过U2。不使用5V给U4供电。

总线空闲时SDA、SCL均应为高；主机通过拉低SDA与SCL进行通信，ACK位由接收方拉低。若任一总线长期为低，检查断线、焊接、电源和模块故障。I²C扫描器只扫描常用有效地址0x08..0x77并报告返回值，不进行未经确认的寄存器写入。

#### 采集与数据单位

AHT20的测量通常需要约80ms，忙标志1表示测量中、0表示完成；建议使用已确认的库或按数据手册进行非阻塞状态机，等待忙位释放且设置总超时。`Wire`传输超时不能替代传感器状态轮询超时。若库内部存在无界等待，需修复、换库或将其隔离为可监控任务。BMP280地址以扫描和ID为准，采样设置从低至中等过采样起步。默认每2秒取得一组环境数据；AHT温湿度与BMP气压分别记录有效性和时间戳。

| 字段 | 单位 | 数据处理 |
|---|---|---|
| temperature_c | °C | 优先AHT温度，BMP温度可作为辅助诊断 |
| humidity_rh | %RH | 0..100，异常值标记无效，不静默截断伪装正常 |
| pressure_pa | Pa | BMP库通常返回Pa，明确记录单位 |
| pressure_hpa | hPa | pressure_pa / 100.0 |
| altitude_m（可选） | m | 基于参考海平面气压估算；不是GPS海拔或可靠的楼层识别 |

初始化失败时仅禁用相关传感器功能；系统其余模块继续工作。显示使用`----`或`Err`表示无效数据，保留最后一次有效值及其时间戳用于诊断，但过期值不得作为实时读数。`NaN`、无穷值、明显超规格读数应判无效。建议6秒无新有效样本即标记STALE，重试间隔5秒起步，上限30秒。

气压与海拔关系（可选，参考模型）：`h = 44330 * (1 - pow(p_hPa / p0_hPa, 0.1903))`。标准参考气压1013.25hPa可用于演示；绝对海拔需当地参考气压，短时间相对高度也受天气变化影响。

### 5.5 U5：红外遥控接收

在确认型号和引脚前，U5保持断电，不允许依据灰/白/黑线颜色或金属壳猜测。目标器件是常见解调型遥控接收头，而非裸光电二极管。若为常见低有效解调接收器，空闲OUT约3.3V，有符合载波频率的红外脉冲时OUT被拉低，输出的是脉冲包络而不是完整38kHz载波。38kHz为常见值而不是本器件已证实的中心频率。

GPIO3只作输入。确定输出结构后按资料决定是否需要上拉；不默认开启下拉。空闲和按键期间用示波器/逻辑分析仪（如有）或GPIO边沿时间日志确认电平极性。若输出是5V、3.3V不支持供电或型号仍不明，不得直接接GPIO3继续试验，应记录阻塞。

推荐Arduino-IRremote 4.x系列（具体版本依据本地工具链验证）。在唯一包含`IRremote.hpp`的编译单元中设置宏后再include；避免多翻译单元重复定义库对象。初始化`IrReceiver.begin(3, DISABLE_LED_FEEDBACK)`，关闭库的板载LED自动反馈，避免影响备用脚/其他模块。

普通遥控（例如常见NEC类）优先记录协议名、地址、命令、位数、原始解码数据及repeat/overflow标志。部分遥控器可能发送较长的完整状态帧或多个子帧，不保证IRremote能识别成协议名；必须保存原始MARK/SPACE时序。可在include之前尝试`#define RAW_BUFFER_LENGTH 750`，根据实际帧长、库版本、内存和溢出情况调整。`RECORD_GAP_MICROS`决定帧分隔，应根据捕获的波形调整，不能随意将多个独立帧合并。检查库在较大gap配置下原始缓冲的数据类型及占用内存。

原始缓冲通常存储采样tick而不是直接的微秒，索引0往往为前导空闲时间；不同版本字段有差异。Agent应查看安装版本的ReceiveDump/ReceiveDemo示例，复制有效数据并转换成µs，记录tick单位、gap、mark/space起始定义及overflow状态，避免`resume()`之后继续引用被复用的缓冲。先复制、调用`IrReceiver.resume()`，再格式化和输出日志，降低漏帧。重复帧根据协议repeat语义处理；学习模式保留重复信息，应用模式默认抑制连续重复触发。

U5 软件接口仅负责红外接收、解码、学习及本机事件分发。实现“按遥控器按钮切换本机显示页面、点亮LED”等功能，作为接收与交互集成实验。

## 6. 软件配置与项目结构

### 6.1 统一配置文件（建议 `include/board_config.h`）

```cpp
#pragma once
#include <Arduino.h>
namespace Board {
constexpr uint8_t I2C_SDA = 0;
constexpr uint8_t I2C_SCL = 1;
constexpr uint32_t I2C_FREQ = 100000;
constexpr uint8_t IR_RX = 3;
constexpr uint8_t TM_STB = 4;
constexpr uint8_t TM_CLK = 5;
constexpr uint8_t TM_DIO = 6;
// 仅这些 GPIO 由应用层外设驱动占用；保留脚不初始化。
constexpr uint32_t ACTIVE_GPIO_MASK = (1UL << I2C_SDA) |
    (1UL << I2C_SCL) | (1UL << IR_RX) |
    (1UL << TM_STB) | (1UL << TM_CLK) | (1UL << TM_DIO);
constexpr uint32_t RESERVED_GPIO_MASK = (1UL << 2) |
    (1UL << 7) | (1UL << 8) | (1UL << 9) | (1UL << 10) |
    (1UL << 11) | (1UL << 12) | (1UL << 13) | (1UL << 14) |
    (1UL << 15) | (1UL << 16) | (1UL << 17) | (1UL << 18) |
    (1UL << 19) | (1UL << 20) | (1UL << 21);
static_assert(ACTIVE_GPIO_MASK == 0x7BU, "REV3.2 GPIO contract changed");
static_assert((ACTIVE_GPIO_MASK & RESERVED_GPIO_MASK) == 0,
              "Application pin conflicts with reserved GPIO");
constexpr bool IR_ACTIVE_LOW_EXPECTED = true; // 实物确认后生效
constexpr bool TM_STB_ACTIVE_LOW = true;
constexpr uint32_t ENV_PERIOD_MS = 2000;
constexpr uint32_t KEY_PERIOD_MS = 25;
constexpr uint32_t KEY_DEBOUNCE_MS = 40;
constexpr uint32_t DISPLAY_PERIOD_MS = 100;
constexpr uint32_t STALE_MS = 6000;
constexpr uint16_t TM_HALF_PERIOD_US = 20;
constexpr uint8_t TM_INITIAL_BRIGHTNESS = 1;
constexpr uint32_t SERIAL_BAUD = 115200;
}
```

配置使用芯片GPIO编号，而不是开发板物理编号。所有驱动引用统一配置，禁止在多个文件分散硬编码。`IR_ACTIVE_LOW_EXPECTED`仅为识别假设，不能自动证明硬件极性或使IRremote支持反相输入。若实测不一致，先解决型号/驱动适配。

### 6.1.1 Agent 可解析的硬件资源合同（YAML）

下列内容用于自动检查端子、信号与驱动所有权。`pin` 为芯片 GPIO 号，`pad` 为开发板端子位置；未确认的属性为 `null` 或明确标记 `expected`。代码、配置、接线清单发生矛盾时停止相关硬件操作并报告差异，不自动重新布线。

```yaml
hardware_rev: "3.2"
document_rev: "FINAL-2.0"
board: "LuatOS CORE ESP32-C3"
usb_variant: null
flash_size_bytes: null
flash_mode: null
supply: usb_5v
logic_voltage: 3.3
application_gpio:
  - {pin: 0, pad: 2, owner: env_i2c, signal: SDA, mode: peripheral_open_drain, idle: HIGH, wire: W01}
  - {pin: 1, pad: 3, owner: env_i2c, signal: SCL, mode: peripheral_open_drain, idle: HIGH, wire: W02}
  - {pin: 3, pad: 20, owner: ir_rx, signal: OUT, mode: input, idle_expected: HIGH, active_expected: LOW, verified: false, wire: W07}
  - {pin: 4, pad: 28, owner: tm1638, signal: STB, mode: open_drain, idle: HIGH, active: LOW, wire: W12}
  - {pin: 5, pad: 27, owner: tm1638, signal: CLK, mode: open_drain, idle: HIGH, write_sample_edge: rising, wire: W11}
  - {pin: 6, pad: 22, owner: tm1638, signal: DIO, mode: bidirectional_open_drain, idle: HIGH, wire: W08}
reserved_gpio:
  boot: [2, 8, 9]
  flash: [11, 12, 13, 14, 15, 16, 17]
  usb: [18, 19]
  uart0: [20, 21]
  unassigned: [7, 10]
board_power_pads:
  3v3: [13, 18, 26]
  5v: [16, 31]
  gnd: [1, 7, 14, 17, 25, 32]
  special_no_connect: [11, 12, 15]
modules:
  U1: {type: esp32_c3, role: controller}
  U2: {type: bidirectional_mosfet_level_shifter, lv: 3.3, hv: 5, unused_channel: 4}
  U3: {type: tm1638_led_key, voltage: 5, stb: 4, clk: 5, dio: 6}
  U4: {type: i2c_environment_sensor, voltage: 3.3, sda: 0, scl: 1, chip_models_expected: [AHT20, BMP280], verified: false}
  U5: {type: ir_receiver, voltage_expected: 3.3, out: 3, polarity_expected: active_low, verified: false}
constraints:
  extra_function_modules: false
  gpio_remap: false
  efuse_write: false
  direct_5v_to_gpio: false
  default_wifi_ble: disabled
  flash_gpio_reconfiguration: false
  test_results_require_evidence: true
```

该 YAML 是设计配置，不是实际设备探测结果。`board_power_pads.special_no_connect` 指本项目未连接的三个特殊物理端子，而不是三个芯片 GPIO。UART0、USB 由实际工具链保留用于下载/日志，不属于应用层可随意配置的 GPIO。不要从 YAML 的 `idle` 字段推导出主动推挽高电平。

### 6.2 推荐依赖

| 名称 | 作用 | 使用约束 |
|---|---|---|
| Arduino-ESP32 | ESP32-C3 Arduino核心 | 记录确切版本、FQBN、Flash/USB设置 |
| Wire | I²C控制 | 使用显式0/1引脚及100kHz |
| Adafruit AHTX0 | AHT温湿度驱动 | 型号确认、检查等待超时 |
| Adafruit BMP280 Library | BMP温压驱动 | 地址和芯片ID确认 |
| Adafruit Unified Sensor / BusIO | 上述库依赖 | 随依赖解析并锁定版本 |
| TM1638plus（可选） | TM1638 Model 1 驱动 | 与电平转换时序实测兼容才启用；否则本地低速驱动 |
| IRremote（Arduino-IRremote） | 红外解码/原始数据捕获 | 检查ESP32-C3与核心版本兼容、禁用反馈LED |

以上为建议依赖而非已安装清单。禁止凭空指定“已验证”版本。Agent应实际查询库管理器、编译测试并把成功版本记录到依赖锁定文件/构建说明。不要混用IRremote旧版2.x API与4.x API。

### 6.3 推荐工程结构（PlatformIO形式，Arduino IDE可做等价组织）

```text
ESP32C3-Integrated/
  platformio.ini           # 实际板型、构建参数及依赖版本
  include/
    board_config.h        # 唯一GPIO与周期来源
    app_types.h           # 状态、事件、单位及有效性
  src/
    main.cpp              # 初始化、调度与错误处理
    drivers/
      env_driver.cpp      # 单一I2C所有者，AHT/BMP识别、采集
      tm1638_driver.cpp   # 单一TM事务所有者，显示、键、LED
      ir_driver.cpp       # 红外解码及原始缓冲复制
    app/
      display_service.cpp # 格式化、页面、脏缓冲提交
      input_service.cpp   # 按键去抖、遥控映射
      system_state.cpp    # 采样、设备健康和错误状态
      diagnostics.cpp     # 串口命令、结构化日志、统计
  docs/
    hardware.md           # 本文件副本
    wiring.csv            # REV3.2连接表
    ir_mapping.json       # 实测遥控码映射
    key_mapping.json      # 实测键位表
    test_report.md        # 实际证据与验收结果
  logs/                   # 编译、烧录、串口及原始IR日志
```

接口契约建议（可调整具体命名，但语义不变）：

```cpp
struct EnvSample {
  float temperatureC, humidityRH, pressurePa;
  bool ahtValid, bmpValid;
  uint32_t ahtTimestampMs, bmpTimestampMs;
};
// EnvDriver: begin(), tick(now), snapshot()
// Tm1638Driver: begin(), setFrame(8段码, LED掩码), setBrightness(), readKeys()
// IrDriver: begin(), poll(), popEvent()；事件拥有自己的raw数据副本
// InputService: update(keys, irEvent, now) -> AppAction
// DisplayService: render(state, now) -> 8个段码和8位LED掩码
```

接口是开发规格而非直接可编译的完整固件。禁止把伪代码或未实现函数标记为已经完成。

## 7. 全系统集成行为

### 7.1 初始化顺序

1. 启动串口日志，打印硬件版本、实际GPIO配置、复位原因、固件版本。
2. 确认U2两侧供电后初始化TM1638接口为空闲态，清屏、LED全灭、低亮度；先证明显示和按键总线基本工作。
3. 初始化Wire的明确引脚，扫描I²C并识别U4；独立记录温湿度/气压是否可用。
4. U5完成实物确认后启动IR接收并关闭反馈LED。若未确认，编译配置保留GPIO3为输入但不启用解码，标记 `UNVERIFIED_HW`。
5. 建立应用状态、清除事件队列，进入循环。任何非主控模块初始化失败都不能使整个程序永久阻塞；应进入降级模式并记录原因。

### 7.2 调度与资源所有权

| 功能 | 推荐周期/触发 | 调度要求 |
|---|---|---|
| IR捕获 | 中断/库机制 | 主循环尽量高频处理，优先复制并resume |
| TM按键读取 | 25ms | 只允许TM驱动访问其三个脚；去抖后发布事件 |
| TM显示提交 | 100ms或内容变化 | 脏缓冲刷新，避免重复整屏写入 |
| U4采样 | 2000ms | 优先非阻塞状态机，I²C由单一所有者操作 |
| 状态日志 | 2000ms或事件发生 | 限速，避免长时间串口阻塞 |
| 失败重试 | 5–30s | 分模块退避，不全局重启 |

使用 `millis()` 无符号差值判断周期，兼容计数回绕；不使用长时间`delay()`串联多个功能。ESP32-C3是单核，禁止将任务固定到不存在的Core 1。默认使用协作式循环。如果传感器库的阻塞采样导致遥控丢帧，则改成分步驱动或独立的低优先级FreeRTOS任务；通过队列/互斥复制数据，不能两个任务同时调用Wire或TM1638。即使IR采样中断仍在运行，解码缓冲未及时恢复也可能漏掉后续帧；必须通过集成压力测试验证。

### 7.3 推荐演示功能（应用层默认方案，可改）

| 本机按键 | 功能 | 说明 |
|---|---|---|
| S1 | 温度页面 | 示例 `t  25.3`，用支持的7段字符 |
| S2 | 湿度页面 | 示例 `H  60.0` |
| S3 | 气压页面 | 示例 `P 1001.2`，单位hPa |
| S4 | 自动轮播开关 | 例如每3秒切换温/湿/压 |
| S5 | 亮度降低 | 0..7限幅 |
| S6 | 亮度提高 | 0..7限幅；供电验证前限制较低亮度 |
| S7 | 红外学习/查看 | 保存下一条有效帧、输出串口原始数据 |
| S8 | 本机LED测试/退出学习 | 非阻塞测试；不影响传感器和IR任务 |

数字显示最多8位，小数点属于附加段而非独立字符位置；例如`P 1001.2`需在段码转换层处理小数点。不能假设所有字母都能由七段数码管正确显示。无效数据、过期数据、错误提示要可区分。LED建议定义为LED1温度页、LED2湿度页、LED3气压页、LED4轮播、LED5传感器健康、LED6 IR接收短时指示、LED7学习模式、LED8故障；实际位置须由逐灯测试映射。IR接收指示以时间戳实现100–200ms熄灭，不用阻塞延时。

遥控映射必须来自学习日志，不硬编码未经实测的遥控码。默认将学习到的不同命令映射到同一应用动作，与本机按键共用事件处理器。红外长帧可保存原始时序及摘要，但不必全部映射为按键动作。

### 7.4 串口诊断协议（建议）

串口115200；命令可实现 `help`、`status`、`scan`、`env`、`keytest`、`ledtest`、`displaytest`、`ir learn`、`ir dump`、`brightness N`。命令由应用层排队执行，不能直接绕开驱动资源所有权。执行scan时暂停正在进行的环境总线事务，不能并发访问I²C。

日志推荐JSON Lines，每行一个合法JSON对象，携带时间、事件、有效性和错误原因。以下是**格式示例，非真实实验结果**：

```json
{"type":"boot","hw_rev":"3.2","gpio":{"sda":0,"scl":1,"ir":3,"stb":4,"clk":5,"dio":6}}
{"type":"i2c_scan","addresses":["0x38","0x76"],"illustrative":true}
{"type":"env","ms":2000,"temp_c":25.3,"humidity_rh":60.0,"pressure_pa":100120,"valid":true,"illustrative":true}
{"type":"ir","protocol":"UNKNOWN","raw_us":[9000,4500,560,560],"complete":false,"illustrative":true}
{"type":"error","module":"U4","code":"I2C_NACK","retry_ms":5000}
```

真实日志必须区分AHT/BMP有效性、过期时间、原始帧完整性；JSON无效浮点用null，不输出裸NaN。长帧日志可用单独文件或分段记录（包含帧ID及顺序）。

## 8. Agent 执行流程：由硬件核验到完整集成

### 8.1 阶段 A：环境与硬件预检（不可跳过）

Agent应先读取现有项目文件、工具配置及硬件文档，记录操作系统、串口设备、板型、可用烧录工具、当前固件和库版本。已有项目优先增量修改，保留用户代码及配置；不得未经必要性评估擦除整个Flash、修改eFuse或改变硬件接线。

- 断开USB及全部外部供电，逐根核对W01–W19；确认3.3V、5V与GND不存在误短接。断电电阻测量注意板载电容充电和半导体导通可能造成读数变化，不能仅依据一次蜂鸣判定短路。
- 确认同名地线/供电端子内部连通；确认LV与HV不是同一个网络。
- 识别U4具体型号或至少确认3.3V供电及I²C引脚；确认U5电压、线序和输出极性所需资料。
- 先单独为U1供电，验证启动、串口和可烧录性。逐阶段断电接入其他模块，禁止带电插拔。
- 首次满载之前验证U1的5V及3.3V实测电压、U2低高压侧、U4和U5实际供电端。若出现异常发热、异味、供电过低、频繁复位或疑似误短接，应立即断电并排查。
- 如果Agent无法操作物理连线、万用表或示波器，应请现场操作者提供必要测量/照片，不得声称自己已做过测量。未通过的硬件阶段保持阻塞或未验证状态。

#### 8.1.1 主控专项预检清单

| 核验项 | 需要记录的证据 | 未通过处理 |
|---|---|---|
| 32个板级端子识别 | 照片/丝印；P08/P09 对照；P12/P15 保留 | 不接不明端子；不依赖旧 EDA 标签 |
| 芯片/板型/USB | 实际芯片识别输出、USB枚举、串口路径 | 先恢复单板下载能力 |
| Flash 与工具链 | 容量、板型说明、编译参数、核心/库版本 | 禁止盲目烧录和改 eFuse |
| D4/D5 默认常灭 | 确认用户是否明确指定板载 LED 实验及目标灯，核对第 5.1.5 节的 Flash 条件、启动代码及库配置 | 当前板缺失熄灯逻辑时先补齐，未知板型禁止直接拉低 |
| GPIO 所有权 | 静态配置表、库初始化检查、可用时的运行期 IO dump | 修正软件冲突，保持物理接线不变 |
| 启动与复位 | 正常启动日志、复位原因；GPIO2/8/9 空置 | 排查启动脚、USB 和供电 |
| U1 供电 | 实测 USB 5V/3V3 与负载条件 | 电压异常先断电；不增加未授权硬件 |

### 8.2 阶段 B：单模块诊断固件

每项应先独立通过，再进入下一阶段；独立测试使用相同GPIO分配，不为临时测试改引脚。建议将测试固件放在独立目录或通过构建目标选择，避免与主工程的setup()/loop()重复定义。

| 测试ID | 对象 | 操作 | 验收证据 |
|---|---|---|---|
| B01 | U1 | 编译、烧录最小串口诊断，重复重启 | 芯片识别、启动日志、复位原因、稳定通信 |
| B02 | U2 | LV/HV供电及低速拉低/释放；检查CH1–3 | 各通道两侧电平实测；CH4未接 |
| B03 | U3数码管 | 全灭、逐位显示、0–9、逐段及小数点 | 8位与段序完整映射；无乱码、无持续闪烁 |
| B04 | U3 LED | 全灭、逐个点亮、再全灭 | LED1–8映射、无相邻灯误亮 |
| B05 | U3按键 | S1–S8逐个按下和释放 | 4字节原始键值、逻辑掩码、去抖事件、CH3反向通信 |
| B06 | U4 I²C | 扫描、读芯片ID（适用时） | 实际地址、状态、驱动选择理由 |
| B07 | U4采集 | 连续采集30组温湿压；轻微改变环境 | 有单位及时间戳的实际读数、无异常值或明确错误码 |
| B08 | U5静态 | 确认线序、电压及空闲输出 | 实物识别、极性、GPIO3输入验证 |
| B09 | U5动态 | 遥控按键多次、长按及长帧（如测试遥控器支持） | 协议/原始脉冲、repeat与overflow信息 |

U2与U3的读键验证是必要项：仅显示正常不能说明DIO双向通信正常。U4压力传感器不应通过吹气、挤压器件或接触液体进行测试；环境变化应温和且符合规格。U5验收限于接收与解码及本机交互。

### 8.3 阶段 C：逐步合并

1. U1 + U2 + U3：完成显示、LED、按键事件闭环。
2. 上述系统 + U4：验证采集期间按键仍响应，显示持续更新，I²C错误不会卡死TM操作。
3. 上述系统 + U5：验证遥控输入与本机按键共用应用动作，采集及刷新期间仍能接收。
4. 全部五模块同时运行：验证初始化、稳定供电、连续交互、红外长帧记录及异常恢复。
5. 在基础集成通过后才增加可选Wi-Fi/BLE，并重新做电源负载和并发测试；默认无网络仍须完成全部基础功能。

### 8.4 阶段 D：烧录与现场测试

若使用 Arduino CLI，可先执行下列命令确认实际环境；变量必须替换为实际值，不能盲目使用示例端口或板名。

```bash
arduino-cli version
arduino-cli core list
arduino-cli lib list
arduino-cli board list
arduino-cli compile --fqbn "$FQBN" "$SKETCH_DIR"
arduino-cli upload --fqbn "$FQBN" -p "$PORT" "$SKETCH_DIR"
arduino-cli monitor -p "$PORT" --config baudrate=115200
```

PowerShell环境使用其变量语法，或直接传入实际字符串。若使用PlatformIO，则先确认`pio device list`及项目中实际environment，再执行`pio run`、上传目标和串口监视。上传前关闭占用同一端口的串口监视器。记录编译、上传及重连日志；成功编译不等于硬件通过。串口不可访问、缺少物理设备或无法操作用户端时，交付可编译候选程序及明确的待现场验证项目，不捏造实测数据。

## 9. 系统级验收标准

以下为建议的最低验收目标，属于本项目设计要求，不是芯片厂商保证值。记录实际次数、失败次数、测量条件及证据，不能预填PASS。若缺少测试设备，用`NOT_TESTED`或`BLOCKED`标识对应项。

| ID | 检验项目 | 建议通过标准 |
|---|---|---|
| C01 | 冷启动与复位 | 全接线后连续10次冷启动进入主程序；无意外下载模式、异常复位 |
| C02 | 电源域 | 空闲与峰值负载时，3.3V和5V均满足各实际器件规格；GPIO侧无5V误入 |
| C03 | 数码管 | 8位、数字0–9及小数点逐一正确；至少两档亮度可控 |
| C04 | LED | 8个LED逐个正确控制；全灭及允许负载下全亮正确 |
| C05 | 按键 | 每个键独立测试10次，共80次；正确产生按下事件，无误触发；同时按键按实际板型能力记录 |
| C06 | 环境采集 | 默认每2秒更新；连续至少30组记录；温/湿/压有效性分离、单位正确；不能以合理范围替代精度校准 |
| C07 | 红外接收 | 固定距离、方向与光照下，普通遥控器至少30次独立按键；目标≥29次正确捕获，无缓冲溢出；型号/条件及实际结果入档 |
| C08 | 长帧 | 如具备可产生长帧的测试遥控器，至少10次按键记录完整原始时序或明确报告分帧情况；不得把截断帧当完整帧 |
| C09 | 集成并发 | 采集、显示、键盘、IR均启用时重复C05/C07关键操作，不能因更新页面或采集数据出现长时间卡死 |
| C10 | 连续运行 | 至少30分钟；记录采样数、错误数、IR溢出、最小剩余堆、复位次数；无非预期重启及持续内存下降 |
| C11 | 故障恢复 | 使用软件注入NACK/超时、过期数据等场景，或断电后按阶段复接；其余功能继续运行，错误可见，恢复后状态更新 |
| C12 | 复现性 | 从干净构建目录按记录版本重新编译，接线与固件GPIO一致，所有实验结果能关联日志/照片 |
| C13 | 板载 D4/D5 默认常灭 | 冷启动、复位及运行期间在暗处观察。除用户明确指定的灯在专项实验中按要求发光外，两灯均不得微亮或闪烁。应熄灭的灯在初始化后对应引脚读回 0，专项实验结束后两脚均读回 0。未目视检查时记录 NOT_TESTED，不以电平代替观察 |

精度验证需要有已知精度的参考仪器、稳定环境和适当测量方法；没有参考设备时只能证明采集功能及重复性，不能声明达到厂家精度。不要通过带电拔掉电源线测试故障隔离，以免通过信号线反向供电。

### 9.1 统一状态词

| 状态 | 含义 |
|---|---|
| PASS | 已执行且有可核查证据满足条件 |
| FAIL | 已执行，未满足条件 |
| BLOCKED | 缺设备、型号、权限、依赖或硬件不符合等阻塞 |
| NOT_TESTED | 尚未执行 |
| DEGRADED | 部分功能不可用，其余经验证仍工作 |

只有必需测试均有PASS证据时才允许称“集成实验通过”。原理图正确、程序静态分析、编译成功、仿真通过分别是不同阶段，不可替代实物测试。
