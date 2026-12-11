# Summarize benchmarks/results/raw_timings.csv (median/min/max of the repetitions; per-item microseconds).
res <- read.csv("benchmarks/results/raw_timings.csv", stringsAsFactors = FALSE)
res$rank[is.na(res$rank)] <- 0L; res$dim[is.na(res$dim)] <- 0L; res$model[is.na(res$model)] <- "none"
key <- c("group", "op", "model", "rank", "dim", "n", "inner")
agg <- aggregate(res$seconds, res[key], function(x) c(median = median(x), min = min(x), max = max(x)))
summ <- cbind(agg[key], as.data.frame(agg$x))
names(summ)[names(summ) %in% c("median", "min", "max")] <- paste0("seconds_", c("median", "min", "max"))
summ$per_item_us <- summ$seconds_median / summ$inner / summ$n * 1e6
write.csv(summ, "benchmarks/results/summary.csv", row.names = FALSE)
cat("summary:", nrow(summ), "rows\n")
