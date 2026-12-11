library(tidyverse)
library(scales)
library(zoo)
library(ggrepel)
library(ggplot2)

# 模組：圖表匯出函式
export_steam_charts <- function(plot_list, output_dir = "steam_charts_output") {
  dir.create(output_dir, showWarnings = FALSE)
  cat(sprintf("\n開始批次匯出圖表至資料夾: '%s' (解析度: 1920x1080)\n", output_dir))
  
  walk(names(plot_list), ~ {
    cat(sprintf(" - 正在匯出: %s ...\n", .x))
    plots <- plot_list[[.x]]
    
    if (!is.null(plots)) {
      safe_name <- str_replace_all(.x, " ", "_")
      if (!is.null(plots$trend)) {
        ggsave(filename = file.path(output_dir, sprintf("%s_trend.png", safe_name)), plot = plots$trend, width = 16, height = 9, dpi = 120)
      }
      if (!is.null(plots$change)) {
        ggsave(filename = file.path(output_dir, sprintf("%s_change.png", safe_name)), plot = plots$change, width = 16, height = 9, dpi = 120)
      }
    } else {
      warning(sprintf("跳過 %s：圖表物件為空 (NULL)。", .x))
    }
  })
  cat(sprintf("\n匯出完成！所有 1920x1080 圖表已存入 '%s' 資料夾。\n", output_dir))
}

# 模組：全域 UI 設定檔
current_os <- Sys.info()["sysname"]
dynamic_font <- ifelse(current_os == "Darwin", "PingFang TC", "Microsoft JhengHei UI")
ui_config <- list(
  font_family = dynamic_font,
  base_size = 15, title_size = 22, subtitle_size = 14, axis_title_size = 16,
  axis_text_size = 13, legend_title_size = 14, legend_text_size = 13,
  label_size = 3.5, watermark_size = 4, nudge_ratio = 0.15,
  segment_color = "#555555", segment_linewidth = 0.8, segment_linetype = "dashed",
  color_normal = "#555555", color_alert = "#d73027", color_text = "#333333"
)

# 模組：建立全域事件字典
event_dict <- list(
  "OS Version" = data.frame(
    date = as.Date(c("2009-10-22", "2012-10-26", "2013-10-17", "2015-07-29", "2020-01-14", "2021-10-05", "2023-01-10", "2025-10-14")),
    label = c("Win 7 正式發售", "Win 8 正式發售", "Win 8.1 正式發售", "Win 10 正式發售", "Win 7 終止支援", "Win 11 正式發售", "Win 8.1 終止支援", "Win 10 終止支援"),
    line_type = c("normal", "normal", "normal", "normal", "alert", "normal", "alert", "alert")
  ),
  "System RAM" = data.frame(
    date = as.Date(c("2013-11-15", "2017-03-23", "2020-11-12", "2022-11-30", "2024-01-19")),
    label = c("PS4/XOne 發售\n(8GB成新遊戲標配)", "PUBG 發售\n(推升 16GB)", "PS5/XSX 發售\n(16GB 成新遊戲標配)", "ChatGPT 問世\n(引爆本地 AI 需求)", "幻獸帕魯發售\n(首次有官方系統推薦為 32GB)"),
    line_type = rep("normal", 5)
  ),
  "Intel CPU Speeds" = data.frame(
    date = as.Date(c("2011-01-09", "2017-10-05", "2021-11-04", "2024-10-24")),
    label = c("Sandy Bridge 發布\n(第2代3.3 GHz 到 3.69 GHz為主力)", "Coffee Lake 發布\n(第8代擴增核心，多核心，時脈降低到2.8 GHz)", "Alder Lake 發布\n(第12代採用大小核，2.3 GHz ~ 2.6 GHz)", "Arrow Lake 發布\n(Core Ultra 2 桌機，時脈復古提升)"),
    line_type = rep("normal", 4)
  ),
  "Physical CPUs" = data.frame(
    date = as.Date(c("2017-03-02", "2017-10-05", "2021-11-04")),
    label = c("Ryzen 第一代發布\n(引爆多核大戰)", "Intel 第8代發布\n(普及 6 核心)", "Intel 第12代發布\n(大小核混合架構，核心數不再等於速度)"),
    line_type = rep("normal", 3)
  ),
  "Video Card Description" = data.frame(
    date = as.Date(c("2016-07-19", "2018-09-20", "2020-09-17", "2022-09-15", "2024-08-20")),
    label = c("GTX 1060 發售\n(一代神卡)", "RTX 20系發售\n(光追元年)", "RTX 30系發售\n(遇上礦潮)", "礦潮崩盤\n(3060起飛)", "黑神話發售\n(推升 40系)"),
    line_type = c("normal", "normal", "normal", "alert", "normal")
  ),
  "VRAM" = data.frame(
    date = as.Date(c("2016-07-19", "2020-09-17", "2022-08-22", "2023-01-24", "2023-02-24", "2024-01-24")),
    label = c("GTX 1060 發售\n(6GB 標準)", "RTX 30系發售\n(推升 8GB)", "Stable Diffusion 開源\n(引爆 12GB AI 繪圖)", "霍格華茲發售\n(8GB 遊戲危機)", "LLaMA 模型外流\n(推升 24GB LLM 需求)", "RTX 40 SUPER 發售\n(普及 12GB/16GB)"),
    line_type = c("normal", "normal", "normal", "alert", "normal", "normal")
  ),
  "Primary Display Resolution" = data.frame(
    date = as.Date(c("2012-08-21", "2018-09-20", "2020-11-12")),
    label = c("CS:GO 發售\n(鞏固 1080p 競技標準)", "RTX 20系發售\n(推動 1440p 普及)", "PS5/XSX 發售\n(家機開始支援4K 帶動 4K 換機潮)"),
    line_type = rep("normal", 3)
  ),
  "Multi-Monitor Desktop Resolution" = data.frame(
    date = as.Date(c("2014-02-18", "2018-01-01", "2020-03-11", "2023-01-01")),
    label = c("實況文化興起\n(推升多螢幕需求)", "144Hz 換機潮\n(雙 1080p 爆發)", "COVID-19 居家辦公\n(多螢幕大爆發)", "1440p 普及化\n(不對稱雙螢幕崛起)"),
    line_type = c("normal", "normal", "alert", "normal")
  ),
  "Language" = data.frame(
    date = as.Date(c("2017-03-23", "2017-10-01", "2018-02-16", "2021-02-09", "2021-08-01", "2022-10-01", "2023-10-01", "2024-10-01", "2025-02-01", "2026-09-01")),
    label = c("PUBG 發售\n(引爆簡中網咖狂熱)", "中國國慶日\n(十一長假突波)", "中國農曆新年\n(春節連假突波)", "蒸汽平台上線\n(政策隔離與盤整)", "永劫無間上市\n防沉迷法規發布", "中國國慶日\n(十一長假突波)", "中國國慶日\n(十一長假突波)", "中國國慶日\n(十一長假突波)", "中國農曆新年\n(春節連假突波)","中國網咖批量更新硬體\n(Steam抽樣異常)"),
    line_type = c("normal", "none", "none", "normal", "normal", "none", "none", "none", "none", "none")
  ),
  "Total Hard Drive Space" = data.frame(
    date = as.Date(c("2013-11-15", "2019-10-25", "2020-11-12")),
    label = c("PS4/XOne 發售\n(淘汰 500GB)", "CoD: MW 發售\n(單款破 200GB 危機)", "PS5/XSX 發售\n(推升 2TB 需求)"),
    line_type = c("normal", "alert", "normal")
  )
)

# 模組：讀取並標準化基礎資料
if (requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()) {
  setwd(dirname(rstudioapi::getActiveDocumentContext()$path))
} else {
  warning("未偵測到 RStudio 環境。請確保工作目錄 (getwd()) 已設定為腳本所在資料夾。")
}

target_file <- "shs.csv"
if (!file.exists(target_file)) {
  stop(sprintf("錯誤：在當前目錄 (%s) 下找不到 '%s'。請確認工作目錄設定是否正確。", getwd(), target_file))
}

df_shs <- read_csv(target_file, show_col_types = FALSE) %>%
  drop_na(name, percentage) %>%
  mutate(date = as.Date(date, format = "%Y/%m/%d")) %>%
  filter(name != "Other", name != "Unspecified", percentage > 0)

df_shs <- df_shs %>%
  mutate(
    name = if_else(
      category == "Video Card Description",
      str_remove(name, "(?i)\\s+(Ti\\s+Super|Ti|Super|XTX|XT|GRE)$"),
      name
    ),
    name = if_else(
      category == "VRAM",
      case_when(
        str_detect(name, "1023 MB|1024 MB") ~ "1 GB",
        str_detect(name, "2047 MB|2048 MB") ~ "2 GB",
        str_detect(name, "3071 MB|3072 MB") ~ "3 GB",
        str_detect(name, "4095 MB|4096 MB") ~ "4 GB",
        str_detect(name, "6143 MB|6144 MB") ~ "6 GB",
        str_detect(name, "8191 MB|8192 MB") ~ "8 GB",
        str_detect(name, "10239 MB|10240 MB") ~ "10 GB",
        str_detect(name, "12287 MB|12288 MB") ~ "12 GB",
        str_detect(name, "16383 MB|16384 MB") ~ "16 GB",
        str_detect(name, "24575 MB|24576 MB") ~ "24 GB",
        TRUE ~ name
      ),
      name
    )
  ) %>%
  group_by(category, name, date) %>%
  summarise(percentage = sum(percentage, na.rm = TRUE), .groups = "drop")

# 模組：定義模組化繪圖函式
generate_category_plots <- function(dataset, target_category, top_n = 10) {
  cat_data <- dataset %>% filter(category == target_category)
  if (nrow(cat_data) == 0) return(NULL)
  
  top_items <- cat_data %>%
    group_by(name) %>%
    summarise(peak_percentage = max(percentage)) %>%
    slice_max(order_by = peak_percentage, n = top_n) %>%
    pull(name)
  
  plot_data <- cat_data %>% 
    filter(name %in% top_items) %>%
    group_by(name) %>%
    arrange(date, .by_group = TRUE) %>%
    mutate(
      clean_percentage = if (target_category == "Language") {
        case_when(date %in% as.Date(c("2020-12-01", "2023-03-01", "2024-05-01", "2026-02-01")) ~ NA_real_, TRUE ~ percentage)
      } else {
        case_when(
          date >= as.Date("2017-08-01") & date <= as.Date("2018-05-01") ~ NA_real_,
          date %in% as.Date(c("2020-12-01", "2022-10-01", "2023-03-01", "2023-10-01", "2024-05-01", "2024-10-01", "2025-02-01", "2026-02-01",  "2026-09-01")) ~ NA_real_,
          TRUE ~ percentage
        )
      },
      smoothed_percentage = if (sum(!is.na(clean_percentage)) >= 2) na.approx(clean_percentage, na.rm = FALSE) else clean_percentage,
      true_change = smoothed_percentage - lag(smoothed_percentage)
    ) %>%
    ungroup()
  
  p_trend <- plot_data %>%
    drop_na(smoothed_percentage) %>% 
    ggplot(aes(x = date, y = smoothed_percentage, color = name)) +
    geom_line(linewidth = 1) + 
    theme_minimal(base_size = ui_config$base_size, base_family = ui_config$font_family) +      
    labs(title = paste("Steam 軟硬體歷史趨勢：", target_category), subtitle = "已修正抽樣異常與雜訊", x = "年份", y = "市佔率", color = "項目名稱") +
    scale_y_continuous(labels = percent_format(accuracy = 1), expand = expansion(mult = c(0, 0.2))) +
    scale_x_date(date_breaks = "2 years", date_labels = "%Y") +
    theme(
      plot.title = element_text(face = "bold", size = ui_config$title_size),        
      plot.subtitle = element_text(size = ui_config$subtitle_size, color = ui_config$color_normal),
      axis.title = element_text(face = "bold", size = ui_config$axis_title_size),        
      axis.text = element_text(size = ui_config$axis_text_size),                        
      legend.title = element_text(face = "bold", size = ui_config$legend_title_size),     
      legend.text = element_text(size = ui_config$legend_text_size)                     
    )
  
  y_max <- max(plot_data$smoothed_percentage, na.rm = TRUE)
  if (is.infinite(y_max) || is.na(y_max)) y_max <- 0.3 
  current_nudge <- y_max * ui_config$nudge_ratio
  
  if (target_category %in% c("Video Card Description", "VRAM")) {
    shadow_label <- paste0("礦潮停滯期\n(", if(target_category=="VRAM") "VRAM" else "玩家", "升級凍結)")
    p_trend <- p_trend +
      annotate("rect", xmin = as.Date("2020-09-17"), xmax = as.Date("2022-09-15"), ymin = -Inf, ymax = Inf, fill = ui_config$color_normal, alpha = 0.15) +
      annotate("text", x = as.Date("2021-09-15"), y = y_max * 0.95, label = shadow_label, color = ui_config$color_normal, fontface = "italic", size = ui_config$watermark_size, alpha = 0.6, family = ui_config$font_family)
  }
  
  if (target_category == "Language") {
    anomaly_data <- plot_data %>% 
      filter(name == "Simplified Chinese" & date %in% as.Date(c("2017-10-01", "2018-02-01", "2021-08-01", "2022-10-01", "2023-10-01", "2024-10-01", "2025-02-01", "2026-09-01")))
    p_trend <- p_trend +
      geom_vline(data = anomaly_data, aes(xintercept = date), color = ui_config$color_alert, linetype = "dotted", linewidth = 0.6, alpha = 0.5) +
      geom_point(data = anomaly_data, aes(x = date, y = percentage), color = ui_config$color_alert, size = 3, shape = 21, fill = "white", stroke = 1.5)
  }
  
  events <- event_dict[[target_category]]
  if (!is.null(events)) {
    min_date <- min(plot_data$date, na.rm = TRUE)
    max_date <- max(plot_data$date, na.rm = TRUE)
    safe_events <- events %>% filter(date >= min_date & date <= max_date)
    
    if (nrow(safe_events) > 0) {
      normal_events <- safe_events %>% filter(line_type == "normal")
      alert_events <- safe_events %>% filter(line_type == "alert")
      
      if (nrow(normal_events) > 0) p_trend <- p_trend + geom_vline(data = normal_events, aes(xintercept = date), color = ui_config$color_normal, linetype = "dashed", linewidth = 0.6, alpha = 0.8)
      if (nrow(alert_events) > 0) p_trend <- p_trend + geom_vline(data = alert_events, aes(xintercept = date), color = ui_config$color_alert, linetype = "dashed", linewidth = 0.7, alpha = 0.8)
      
      p_trend <- p_trend + geom_label_repel(
        data = safe_events, 
        aes(x = date, y = y_max, label = paste0(format(date, "%Y-%m-%d"), "\n", label)),
        nudge_y = current_nudge,              
        direction = "both", box.padding = 0.5, point.padding = 0.5, force = 5, max.overlaps = Inf, min.segment.length = 0, 
        hjust = 0.5, segment.color = ui_config$segment_color, segment.linetype = ui_config$segment_linetype, segment.size = ui_config$segment_linewidth, 
        fill = alpha("white", 0.8), color = ui_config$color_text, family = ui_config$font_family, size = ui_config$label_size, fontface = "bold", inherit.aes = FALSE      
      ) + coord_cartesian(clip = "off") + theme(plot.margin = margin(t = 90, r = 30, b = 10, l = 30))
    }
  }
  
  momentum_data <- plot_data %>%
    filter(!is.na(true_change)) %>%
    group_by(name) %>%
    slice_max(order_by = true_change, n = 1, with_ties = FALSE) %>%
    ungroup() %>%
    slice_max(order_by = true_change, n = 5, with_ties = FALSE) %>%
    mutate(event_label = reorder(paste0(name, "\n(", format(date, "%Y-%m"), ")"), true_change))
  
  p_change <- ggplot(data = momentum_data, aes(x = true_change, y = event_label, fill = name)) +
    geom_col(width = 0.7) + 
    geom_text(aes(label = percent(true_change, accuracy = 0.1)), hjust = -0.2, family = ui_config$font_family, size = ui_config$label_size, fontface = "bold") +
    theme_minimal(base_size = ui_config$base_size, base_family = ui_config$font_family) +      
    theme(
      legend.position = "none", 
      axis.text.y = element_text(face = "bold", size = ui_config$axis_text_size, color = ui_config$color_text),
      axis.title.x = element_text(face = "bold", size = ui_config$axis_title_size),
      plot.title = element_text(face = "bold", size = ui_config$title_size),
      plot.subtitle = element_text(size = ui_config$subtitle_size, color = ui_config$color_normal),
      plot.margin = margin(t = 10, r = 60, b = 10, l = 10) 
    ) + 
    labs(title = paste("Steam 軟硬體歷史單月爆發力 Top 5：", target_category), subtitle = "各項目歷史最高單月增長率事件 (已排除抽樣異常)", x = "單月最高變化百分比 (Max MoM Change)", y = NULL) +
    scale_x_continuous(labels = percent_format(accuracy = 0.1), expand = expansion(mult = c(0, 0.15)))
  
  return(list(trend = p_trend, change = p_change))
}

# 模組：批次檢視與輸出所有圖表
target_categories <- c(
  "OS Version", "System RAM", "Intel CPU Speeds", "Physical CPUs", 
  "Video Card Description", "VRAM", "Primary Display Resolution", 
  "Multi-Monitor Desktop Resolution", "Language", "Total Hard Drive Space"
)

all_plots <- lapply(target_categories, function(cat) generate_category_plots(dataset = df_shs, target_category = cat))
names(all_plots) <- target_categories

walk(names(all_plots), ~ {
  cat(sprintf("\n========== 正在渲染類別: %s ==========\n", .x))
  plots <- all_plots[[.x]]
  if (!is.null(plots)) {
    if (!is.null(plots$trend)) print(plots$trend)
    if (!is.null(plots$change)) print(plots$change)
  } else {
    warning(sprintf("跳過 %s：圖表物件為空 (NULL)。", .x))
  }
})
export_steam_charts(plot_list = all_plots)
<<<<<<< Updated upstream
# 1. 篩選出 RTX 40 與 50 系列獨立顯卡資料
# 原因：避開歷史神卡的市佔率排擠效應，專門觀察近代兩代顯卡的交替走勢
df_rtx_40_50 <- df_cleaned %>%
=======
# 1. 篩選出 RTX 40 與 50 系列獨立顯卡資料，並執行與主程式一致的異常清洗與線性內插
df_rtx_40_50 <- df_shs %>%
>>>>>>> Stashed changes
  filter(
    category == "Video Card Description",
    # 鎖定 RTX 40 或 50 開頭的型號，且排除筆電版 (Laptop) 以維持桌面市場純粹性
    str_detect(name, "NVIDIA GeForce RTX (40|50)[0-9]{2}"),
    !str_detect(name, "Laptop"),
    # 限制時間軸從 2022 年底（40系剛發售前夕）開始，讓圖表比例更聚焦
    date >= as.Date("2022-10-01")
<<<<<<< Updated upstream
  )

# 2. 繪製 RTX 40 / 50 系列專屬趨勢圖
p_rtx_modern <- ggplot(df_rtx_40_50, aes(x = date, y = percentage_clean, color = name, group = name)) +
  # 畫出折線與數據節點
  geom_line(linewidth = 1.2, alpha = 0.9) +
  geom_point(size = 1.5, alpha = 0.7) +
  
  # 標示 2026-09-01 異常清洗點（讓評審知道這裡原本有網咖突波但已被內插修正）
  geom_vline(xintercept = as.Date("2026-09-01"), linetype = "dashed", color = "#d73027", linewidth = 0.8) +
  annotate(
    "text", x = as.Date("2026-09-01"), y = max(df_rtx_40_50$percentage_clean, na.rm = TRUE) * 0.95,
    label = "2026-09 抽樣突波\n(已執行線性內插清洗)", color = "#d73027", 
    hjust = 1.05, size = 3.5, fontface = "bold", family = ui_config$font_family
=======
  ) %>%
  group_by(name) %>%
  arrange(date, .by_group = TRUE) %>%
  mutate(
    # 遮罩異常月份（與 generate_category_plots 維持完全一致的黑名單日期）
    clean_percentage = case_when(
      date %in% as.Date(c("2020-12-01", "2022-10-01", "2023-03-01", "2023-10-01", 
                          "2024-05-01", "2024-10-01", "2025-02-01", "2026-02-01", 
                          "2026-09-01")) ~ NA_real_,
      TRUE ~ percentage
    ),
    # 執行線性內插填補遺失值（確保至少有2個有效點才執行，避免新卡剛出時報錯）
    smoothed_percentage = if (sum(!is.na(clean_percentage)) >= 2) na.approx(clean_percentage, na.rm = FALSE) else clean_percentage
  ) %>%
  ungroup()

# 計算 Y 軸最大值與標籤偏移量（對齊主程式視覺比例）
y_max_rtx <- max(df_rtx_40_50$smoothed_percentage, na.rm = TRUE)
nudge_rtx <- y_max_rtx * ui_config$nudge_ratio

# 2. 繪製 RTX 40 / 50 系列專屬趨勢圖
p_rtx_modern <- df_rtx_40_50 %>%
  drop_na(smoothed_percentage) %>%
  ggplot(aes(x = date, y = smoothed_percentage, color = name, group = name)) +
  geom_line(linewidth = 1.2, alpha = 0.9) +
  geom_point(size = 1.5, alpha = 0.7) +
  
  # 標示 2026-09-01 異常清洗點（呼應報告中的網咖重複抽樣論述）
  geom_vline(xintercept = as.Date("2026-09-01"), linetype = "dashed", color = ui_config$color_alert, linewidth = 0.8) +
  annotate(
    "text", x = as.Date("2026-09-01"), y = y_max_rtx * 0.95,
    label = "2026-09 抽樣突波\n(已執行線性內插清洗)", color = ui_config$color_alert, 
    hjust = 1.05, size = ui_config$label_size, fontface = "bold", family = ui_config$font_family
>>>>>>> Stashed changes
  ) +
  
  # 格式化 X 軸（每半年一個刻度）與 Y 軸（百分比）
  scale_x_date(date_breaks = "6 months", date_labels = "%Y-%m") +
<<<<<<< Updated upstream
  scale_y_continuous(labels = percent_format(accuracy = 0.1)) +
  
  # 套用你既有的全域 UI 主題設定
=======
  scale_y_continuous(labels = percent_format(accuracy = 0.1), expand = expansion(mult = c(0, 0.2))) +
  
  # 套用全域 UI 主題設定
>>>>>>> Stashed changes
  theme_minimal(base_size = ui_config$base_size, base_family = ui_config$font_family) +
  theme(
    plot.title = element_text(face = "bold", size = ui_config$title_size),
    plot.subtitle = element_text(size = ui_config$subtitle_size, color = ui_config$color_normal),
    axis.title = element_text(face = "bold", size = ui_config$axis_title_size),
    axis.text = element_text(size = ui_config$axis_text_size, color = ui_config$color_text),
    legend.title = element_text(face = "bold", size = ui_config$legend_title_size),
    legend.text = element_text(size = ui_config$legend_text_size),
    panel.grid.minor = element_blank()
  ) +
  labs(
    title = "近代顯卡世代交替：NVIDIA RTX 40 與 50 系列市佔趨勢",
    subtitle = "排除筆電版本與歷史長尾效應，聚焦 2022 年底至今之桌面級主流顯卡消長",
    x = "統計年份與月份",
    y = "市佔率",
    color = "顯示卡型號"
  )

<<<<<<< Updated upstream
=======
# 動態疊加 event_dict 中 2022-10-01 之後的顯卡歷史事件（如《黑神話：悟空》發售）
rtx_events <- event_dict[["Video Card Description"]] %>% 
  filter(date >= as.Date("2022-10-01") & date <= max(df_rtx_40_50$date, na.rm = TRUE))

if (nrow(rtx_events) > 0) {
  p_rtx_modern <- p_rtx_modern +
    geom_vline(data = rtx_events, aes(xintercept = date), color = ui_config$color_normal, linetype = "dashed", linewidth = 0.6, alpha = 0.8) +
    geom_label_repel(
      data = rtx_events,
      aes(x = date, y = y_max_rtx, label = paste0(format(date, "%Y-%m-%d"), "\n", label)),
      nudge_y = nudge_rtx,
      direction = "both", box.padding = 0.5, point.padding = 0.5, force = 5, max.overlaps = Inf, min.segment.length = 0,
      hjust = 0.5, segment.color = ui_config$segment_color, segment.linetype = ui_config$segment_linetype, segment.size = ui_config$segment_linewidth,
      fill = alpha("white", 0.8), color = ui_config$color_text, family = ui_config$font_family, size = ui_config$label_size, fontface = "bold", inherit.aes = FALSE
    ) +
    coord_cartesian(clip = "off") +
    theme(plot.margin = margin(t = 90, r = 30, b = 10, l = 30))
}

>>>>>>> Stashed changes
# 顯示圖表
print(p_rtx_modern)

# 3. 匯出至資料夾
ggsave(
  filename = file.path("steam_charts_output", "rtx_40_50_trend.png"),
  plot = p_rtx_modern,
  width = 16,
  height = 9,
  dpi = 120
<<<<<<< Updated upstream
)
=======
)
cat("RTX 40/50 系列專屬趨勢圖已成功匯出至 steam_charts_output/rtx_40_50_trend.png\n")
>>>>>>> Stashed changes
