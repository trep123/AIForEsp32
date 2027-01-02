#include "panel.h"

#include <Arduino.h>

#include <array>
#include <cstdint>

namespace panel {
namespace {
constexpr uint8_t kStrobe = 4;
constexpr uint8_t kClock = 5;
constexpr uint8_t kData = 6;
constexpr unsigned kDelayUs = 20;
constexpr uint8_t kAutoIncrement = 0x40;
constexpr uint8_t kFirstAddress = 0xc0;
constexpr uint8_t kEnableLowBrightness = 0x89;
constexpr uint8_t kDash = 0x40;
constexpr std::array<uint8_t, 16> kDigits{0x3f, 0x06, 0x5b, 0x4f, 0x66,
                                          0x6d, 0x7d, 0x07, 0x7f, 0x6f,
                                          0x77, 0x7c, 0x39, 0x5e, 0x79, 0x71};
using Segments = std::array<uint8_t, 8>;

void write_byte(uint8_t value) noexcept {
    // 从最低位开始，先稳定数据，再释放时钟产生上升沿。
    for (int bit = 0; bit < 8; ++bit) {
        digitalWrite(kClock, LOW);
        digitalWrite(kData, value & 1U);
        delayMicroseconds(kDelayUs);
        digitalWrite(kClock, HIGH);
        delayMicroseconds(kDelayUs);
        value >>= 1;
    }
}

void select_chip(bool selected) noexcept {
    digitalWrite(kStrobe, selected ? LOW : HIGH);
    delayMicroseconds(kDelayUs);
    if (!selected) {
        digitalWrite(kData, HIGH);
    }
}

void send_command(uint8_t command) noexcept {
    select_chip(true);
    write_byte(command);
    select_chip(false);
}

void write_frame(const Segments& segments) noexcept {
    send_command(kAutoIncrement);
    select_chip(true);
    write_byte(kFirstAddress);
    for (const auto pattern : segments) {
        write_byte(pattern);
        write_byte(0);  // 奇数地址对应独立指示灯，全部关闭。
    }
    select_chip(false);
}
}  // namespace

void begin() noexcept {
    for (const auto pin : {kStrobe, kClock, kData}) {
        pinMode(pin, OUTPUT_OPEN_DRAIN);
        digitalWrite(pin, HIGH);
    }
    delayMicroseconds(kDelayUs);
    write_frame({});
    send_command(kEnableLowBrightness);
}

void show(const char* digits) noexcept {
    Segments segments{};
    for (auto& pattern : segments) {
        const char digit = *digits++;
        pattern = digit == '-' ? kDash : kDigits[digit <= '9' ? digit - '0' : digit - 'A' + 10];
    }
    write_frame(segments);
}

bool pressed() noexcept {
    select_chip(true);
    write_byte(0x42);
    digitalWrite(kData, HIGH);  // 释放开漏线，第一字节最低位对应 S1。
    delayMicroseconds(kDelayUs);
    bool down = false;
    for (int bit = 0; bit < 32; ++bit) {
        digitalWrite(kClock, LOW);
        delayMicroseconds(kDelayUs);
        if (bit == 0) {
            down = digitalRead(kData) == HIGH;
        }
        digitalWrite(kClock, HIGH);
        delayMicroseconds(kDelayUs);
    }
    select_chip(false);
    return down;
}
}  // namespace panel
