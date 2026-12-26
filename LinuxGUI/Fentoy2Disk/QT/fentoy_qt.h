/******************************************************************************
 * fentoy_qt.h
 *
 * Copyright (c) 2021, longpanda <admin@ventoy.net>
 *
 * This program is free software; you can redistribute it and/or
 * modify it under the terms of the GNU General Public License as
 * published by the Free Software Foundation; either version 3 of the
 * License, or (at your option) any later version.
 * 
 * This program is distributed in the hope that it will be useful, but
 * WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
 * General Public License for more details.
 * 
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, see <http://www.gnu.org/licenses/>.
 *
 */
#ifndef __FENTOY_QT_H__
#define __FENTOY_QT_H__

int fentoy_disk_init(void);
void fentoy_disk_exit(void);
int fentoy_http_init(void);
void fentoy_http_exit(void);
int fentoy_log_init(void);
void fentoy_log_exit(void);
void *get_refresh_icon_raw_data(int *len);
void *get_secure_icon_raw_data(int *len);
void *get_window_icon_raw_data(int *len);
int fentoy_func_handler(const char *jsonstr, char *jsonbuf, int buflen);
const char * fentoy_code_get_cur_language(void);
int fentoy_code_get_cur_part_style(void);
void fentoy_code_set_cur_part_style(int style);
int fentoy_code_get_cur_show_all(void);
void fentoy_code_set_cur_show_all(int show_all);
void fentoy_code_set_cur_language(const char *lang);
void fentoy_code_save_cfg(void);
void fentoy_code_refresh_device(void);
int fentoy_code_is_busy(void);
int fentoy_code_get_percent(void);
int fentoy_code_get_result(void);

#endif /* __FENTOY_QT_H__ */


