# 红外学习与回发

按 [REV 3.3 接线图](../ESP32C3_integrated_V3.svg) 连接。接收 OUT 经 HV4/LV4 到 GPIO3，发射 DAT 接 GPIO10。直连前须确认 DAT 接受 3.3 V 且不会回送 5 V。TM1638 的 STB、CLK、DIO 分别接 GPIO4、5、6。

使用 Arduino-ESP32 4.0.0。在仓库根目录执行以下命令。

```sh
arduino-cli lib install IRremote@4.7.1
board=esp32:esp32:esp32c3:FlashMode=dio,FlashSize=4M,CDCOnBoot=default
arduino-cli compile -b "$board" ir_replay
arduino-cli upload -b "$board" -p /dev/ttyACM0 ir_replay
```

1. 上电显示八条横线。未学习时按 S1，115200 波特率串口输出 S1 EMPTY。
2. 遥控器对准接收头短按一次。核对串口 RX 和数码管。十六进制值左补零至至少八位，取左八位，B、D 显示为 b、d。
3. 发射头对准目标电器，按 S1 一次，串口输出 TX。以目标电器响应验证回发。长按 S1 只触发一次。
4. 换键学习后再试。仅在 RAM 保留最近一组信号，重启清空。发送期间暂停接收。

通用脉冲协议和未知协议按小于 55 ms 的间隔合并，最多保存 1600 个时序值，显示首段前八位。未知协议显示库的哈希值，按 38 kHz 回放采样时序。长帧、多帧空调指令及其他载波频率可能无法复现。
