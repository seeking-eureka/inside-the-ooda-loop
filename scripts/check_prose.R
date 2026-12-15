# Lists digits typed into prose. Numbers must come from inline R; years are allowed.
pages <- list.files(".", pattern = "\\.qmd$")
found <- FALSE
for (p in pages) {
  x <- paste(readLines(p, warn = FALSE), collapse = "\n")
  blank <- function(x, pattern) {
    m <- gregexpr(pattern, x, perl = TRUE)
    regmatches(x, m) <- lapply(regmatches(x, m), \(s) gsub("[^\n]", "", s))
    x
  }
  for (pat in c("(?s)^---\n.*?\n---\n", "(?s)```.*?\n```", "(?s)\\$\\$.*?\\$\\$", "\\$[^$\n]+\\$",
                "`[^`\n]*`", "\\]\\([^)]*\\)", "\\{[^}\n]*\\}")) x <- blank(x, pat)
  lines <- strsplit(x, "\n")[[1]]
  lines <- sub("^\\d+\\. ", "", lines)
  lines <- gsub("\\b(19|20)\\d\\d\\b|Unit 42|SHA-256", "", lines)
  hit <- grep("\\d", lines)
  if (length(hit)) {
    found <- TRUE
    cat(sprintf("%s: %s\n", p, lines[hit]), sep = "")
  }
}
if (!found) cat("No typed numbers in prose.\n") else quit(status = 1)
