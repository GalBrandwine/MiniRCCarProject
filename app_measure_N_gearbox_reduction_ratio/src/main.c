/*
 * Copyright (c) 2021 Nordic Semiconductor ASA
 * SPDX-License-Identifier: Apache-2.0
 */

#include <zephyr/kernel.h>
#include <zephyr/logging/log.h>
#include <zephyr/app_version.h>
#include <zephyr/drivers/gpio.h>
static const struct gpio_dt_spec hall_a =
GPIO_DT_SPEC_GET_BY_IDX(DT_PATH(zephyr_user), hall_gpios, 0);
static const struct gpio_dt_spec hall_b =
GPIO_DT_SPEC_GET_BY_IDX(DT_PATH(zephyr_user), hall_gpios, 1);

LOG_MODULE_REGISTER(main, CONFIG_APP_LOG_LEVEL);
int main(void)
{

	printk("Zephyr Measure N Gearbox Reduction Ratio Application %s\n", APP_VERSION_STRING);


	if (hall_a.port) {
		gpio_pin_configure_dt(&hall_a, GPIO_INPUT);
	}
	if (hall_b.port) {
		gpio_pin_configure_dt(&hall_b, GPIO_INPUT);
	}

	while (1) {
		/* Returns logical level (1 = active, 0 = inactive) or negative errno */
		int o_a = gpio_pin_get_dt(&hall_a);
		if (o_a < 0) {
			printk("Error %d: failed to read pin\n", o_a);
		}
		int o_b = gpio_pin_get_dt(&hall_b);
		if (o_b < 0) {
			printk("Error %d: failed to read pin\n", o_b);
		}

		printk("hall_a,hall_b state: %d,%d\n", o_a, o_b);


		k_sleep(K_MSEC(10));
	}
	return 0;


}
