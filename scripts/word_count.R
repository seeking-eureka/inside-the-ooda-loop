# Narrative words per page. Excludes YAML, code, tables, callout titles, math and reader notes.
budget <- c(index = 900, tempo = 700, model = 900, `ai-attacker` = 750, game = 900,
            interventions = 750, robustness = 800, reproducibility = 700)
total_cap <- 6000

count_words <- function(path) {
  x <- paste(readLines(path, warn = FALSE), collapse = "\n")
  x <- sub("(?s)^---\n.*?\n---\n", "", x, perl = TRUE)
  x <- gsub("(?s)```.*?\n```", " ", x, perl = TRUE)
  x <- gsub("(?s)\\$\\$.*?\\$\\$", " ", x, perl = TRUE)
  x <- gsub("`r [^`]*`", "N", x)
  lines <- strsplit(x, "\n")[[1]]
  callout_title <- which(grepl("^::: \\{\\.callout", lines)) + 1
  if (length(callout_title)) lines <- lines[-callout_title[grepl("^## ", lines[callout_title])]]
  lines <- lines[!grepl("^\\*\\*(How to read|What the)|^:::|^\\|", lines)]
  words <- unlist(strsplit(lines, "\\s+"))
  sum(grepl("[[:alnum:]]", words))
}

n <- sapply(names(budget), \(p) count_words(paste0(p, ".qmd")))
print(data.frame(page = names(budget), words = n, budget = budget, row.names = NULL))
cat("total:", sum(n), "of", total_cap, "\n")

notes <- unlist(lapply(names(budget), \(p) {
  l <- grep("^\\*\\*(How to read|What the)", readLines(paste0(p, ".qmd")), value = TRUE)
  w <- sapply(strsplit(gsub("`r [^`]*`", "N", l), "\\s+"), length)
  setNames(w, rep(p, length(w)))
}))
cat("reader notes:", length(notes), "| words min/max:", range(notes), "| total:", sum(notes), "\n")
if (any(notes > 85)) print(notes[notes > 85])
if (sum(n) > total_cap || any(n > 1.15 * budget)) quit(status = 1)
