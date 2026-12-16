/**
 * @file        tm1638_clock.ino
 * @author      唐炳林-20260205028
 * @date        2026-12-17 00:01
 * @brief       初始化板载灯，接收串口校时并驱动北京时间显示。
 * @copyright   Copyright (c) 2026 唐炳林-20260205028. All rights reserved.
 */

#include <Arduino.h>
#include <esp_timer.h>

#include <array>
#include <cstdint>

#include "clock_display.h"

namespace {
constexpr uint8_t kD4 = 12;
constexpr uint8_t kD5 = 13;
constexpr int kDaySeconds = 86400;
constexpr int64_t kSecondUs = 1000000;

class Clock {
public:
    void poll() noexcept {
        // 限制单轮处理量，连续输入也不能阻塞刷新。
        for (int i = 0; i < 32 && Serial.available() > 0; ++i) {
            accept(Serial.read());
        }
        if (start_seconds_ < 0) {
            return;
        }
        const auto elapsed = (esp_timer_get_time() - start_us_) / kSecondUs;
        const int current = static_cast<int>((start_seconds_ + elapsed) % kDaySeconds);
        if (current != previous_) {
            previous_ = current;
            clock_display::show(current);
            Serial.printf("%02d-%02d-%02d D4=%d D5=%d\n", current / 3600, current / 60 % 60,
                          current % 60, digitalRead(kD4), digitalRead(kD5));
        }
    }

private:
    void accept(int ch) noexcept {
        if (ch == '\r' || ch == '\n') {
            if (length_ == digits_.size() && !invalid_) {
                synchronize();
            } else if (invalid_ || length_ != 0) {
                Serial.println("ERR HHMMSS");
            }
            length_ = 0;
            invalid_ = false;
        } else if (ch >= '0' && ch <= '9' && length_ < digits_.size()) {
            digits_[length_++] = ch - '0';
        } else {
            invalid_ = true;
        }
    }

    void synchronize() noexcept {
        const int hour = digits_[0] * 10 + digits_[1];
        const int minute = digits_[2] * 10 + digits_[3];
        const int second = digits_[4] * 10 + digits_[5];
        if (hour >= 24 || minute >= 60 || second >= 60) {
            Serial.println("ERR HHMMSS");
            return;
        }
        start_us_ = esp_timer_get_time();
        start_seconds_ = hour * 3600 + minute * 60 + second;
        previous_ = -1;
    }

    std::array<int, 6> digits_{};
    std::size_t length_ = 0;
    bool invalid_ = false;
    int start_seconds_ = -1;
    int previous_ = -1;
    int64_t start_us_ = 0;
};
}  // namespace

void setup() {
    // 仅用于已确认外置 DIO Flash 且两脚未接 Flash 的合宙板。
    for (const auto pin : {kD4, kD5}) {
        pinMode(pin, OUTPUT);
        digitalWrite(pin, LOW);
    }
    Serial.begin(115200);
    clock_display::begin();
    clock_display::show(-1);
    Serial.println("READY HHMMSS");
}

void loop() {
    static Clock clock_state;
    clock_state.poll();
    delay(10);
}
