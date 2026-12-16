is_wrapped <- function(x) is.list(x) && "value" %in% names(x)

unwrap <- function(x) {
  if (is_wrapped(x)) return(x$value)
  if (is.list(x)) return(lapply(x, unwrap))
  x
}

collect_provenance <- function(x, path = character()) {
  if (is_wrapped(x)) {
    src <- c(x$source, x$assumption, x$note)
    return(tibble::tibble(
      path = list(path),
      kind = if (!is.null(x$source)) "source" else if (!is.null(x$assumption)) "assumption" else NA_character_,
      text = if (is.null(src)) NA_character_ else paste(src, collapse = " | ")
    ))
  }
  if (is.list(x) && !is.null(names(x))) {
    return(purrr::map(names(x), \(nm) collect_provenance(x[[nm]], c(path, nm))) |> purrr::list_rbind())
  }
  tibble::tibble(path = list(path), kind = NA_character_, text = NA_character_)
}

load_params <- function(path = "params.yml") {
  raw <- yaml::read_yaml(path)
  P <- unwrap(raw)
  attr(P, "provenance") <- collect_provenance(raw)
  P
}

set_param <- function(P, path, value) {
  stopifnot(!is.null(P[[path]]))
  P[[path]] <- value
  P
}

# The model as the Python reference built it: no ransom in the defender's loss,
# backups do not change the pay rate, and only the original sensitivities.
reference_params <- function(P) {
  P$loss$include_ransom <- FALSE
  P$interventions$immutable_backups$pay_rate_encrypt_mult <- NULL
  P$sensitivity <- P$sensitivity[seq_len(P$tolerances$reference_sensitivities)]
  P
}

param_unit <- function(name) {
  dplyr::case_when(
    grepl("per_h_musd", name) ~ "$M per hour",
    grepl("_musd", name) ~ "$M",
    grepl("_h$|_h_band$|^hours$", name) ~ "hours",
    grepl("_per_year$", name) ~ "per year",
    TRUE ~ ""
  )
}

param_table <- function(P) {
  prov <- attr(P, "provenance")
  fmt_value <- function(v) {
    if (is.list(v)) return(sprintf("%d entries (see params.yml)", length(v)))
    paste(format(v, trim = TRUE, scientific = FALSE, drop0trailing = TRUE, big.mark = ""), collapse = ", ")
  }
  tibble::tibble(
    group = purrr::map_chr(prov$path, 1),
    name = purrr::map_chr(prov$path, \(p) paste(p[-1], collapse = ".")),
    value = purrr::map_chr(prov$path, \(p) {
      v <- if (length(p) == 1) P[[p[1]]] else P[[p]]
      fmt_value(v)
    }),
    unit = param_unit(purrr::map_chr(prov$path, \(p) p[length(p)])),
    source_or_assumption = prov$text
  ) |>
    dplyr::mutate(name = dplyr::if_else(name == "", group, name))
}
