/**
 * @file        clock_display.h
 * @author      唐炳林-20260205028
 * @date        2026-12-17 00:01
 * @brief       定义 TM1638 八位时钟显示接口。
 * @copyright   Copyright (c) 2026 唐炳林-20260205028. All rights reserved.
 */

#ifndef TM1638_CLOCK_CLOCK_DISPLAY_H_
#define TM1638_CLOCK_CLOCK_DISPLAY_H_

namespace clock_display {
/**
 * @brief 初始化开漏引脚，清除显示和指示灯。
 * @note 仅由主任务调用，不抛异常，无返回值。
 */
void begin() noexcept;

/**
 * @brief 显示时分秒，未校时显示横线。
 * @param seconds 按值传入当天秒数 0 至 86399，其他值表示未校时。
 * @note 仅由主任务调用，不抛异常，无返回值。
 */
void show(int seconds) noexcept;
}  // namespace clock_display

#endif
