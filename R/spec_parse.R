# Parser for the clap `--help` text that terrio prints. Each command's help
# becomes one spec <Usage> (docs/spec-format.md). The result is a parser-level
# draft: access modes and roles are placeholders until the overrides apply.
# Base R only. No I/O.

#' Parse one command's `--help` text into a spec Usage
#'
#' Internal. `text` is the help as a character vector (one element per line)
#' or a single string. `path` is the command path after `terrio`, space
#' separated (`"warp"`, `"vsi delete"`, `"_root"`).
#' @noRd
.parse_terrio_help <- function(text, path) {
  lines <- .help_lines(text)
  u <- grep("^Usage:", lines)[1]
  if (is.na(u)) {
    stop("No `Usage:` line in help text for `", path, "`.", call. = FALSE)
  }
  usage <- sub("^Usage:\\s*", "", lines[u])
  description <- .help_description(lines[seq_len(u - 1)])
  args <- .help_args(
    usage,
    .help_block(lines, "Arguments:"),
    .help_option_lines(lines)
  )
  leaf <- sub("^.* ", "", path)
  full_path <- if (identical(path, "_root")) "terrio" else paste("terrio", path)

  list(
    name = leaf,
    full_path = full_path,
    description = description,
    family = NA_character_,
    input_arguments = args,
    output_arguments = list(),
    input_output_arguments = list(),
    subalgorithms = .help_subcommands(.help_block(lines, "Commands:")),
    semantics = list(
      idempotent = NA,
      mutates_in_place = FALSE,
      read_only = FALSE,
      pipeline_streamable = FALSE
    )
  )
}

#' Names of the subcommands in a help text (without `help`)
#' @noRd
.list_subcommands <- function(text) {
  lines <- .help_lines(text)
  subs <- .help_subcommands(.help_block(lines, "Commands:"))
  vapply(subs, function(s) s$name, character(1))
}

# --- text helpers --------------------------------------------------------

.help_lines <- function(text) {
  x <- paste(text, collapse = "\n")
  if (!nzchar(x)) {
    return(character())
  }
  strsplit(x, "\n", fixed = TRUE)[[1]]
}

# Collapse parts into one line of single-spaced text.
.help_join <- function(parts) {
  trimws(gsub("\\s+", " ", paste(parts, collapse = " ")))
}

# Lower-case R-safe key: non-alphanumeric runs become `_`.
.help_key <- function(x) {
  k <- tolower(gsub("[^A-Za-z0-9]+", "_", x))
  gsub("^_+|_+$", "", k)
}

# First paragraph of the text before `Usage:`.
.help_description <- function(pre) {
  p <- trimws(pre)
  s <- which(nzchar(p))
  if (!length(s)) {
    return("")
  }
  p <- p[s[1]:length(p)]
  stop_i <- which(!nzchar(p))[1]
  if (!is.na(stop_i)) {
    p <- p[seq_len(stop_i - 1)]
  }
  .help_join(p)
}

# Lines of the block under heading line `i`, up to the first unindented
# non-blank line. Blank lines are internal: clap's long layout separates
# entries with them and may also break a description into paragraphs.
.help_block_at <- function(lines, i) {
  rest <- lines[-seq_len(i)]
  end <- which(nzchar(rest) & !startsWith(rest, " "))
  body <- if (length(end)) rest[seq_len(end[1] - 1)] else rest
  while (length(body) && !nzchar(trimws(body[length(body)]))) {
    body <- body[-length(body)]
  }
  body
}

# Lines of a `Header:` block, up to the first unindented non-blank line.
.help_block <- function(lines, header) {
  h <- which(trimws(lines) == header)
  if (!length(h)) {
    return(character())
  }
  .help_block_at(lines, h[1])
}

# Lines of every options section: `Options:` first, then every other
# `<Words> options:` heading (for example `Point cloud options:`) in file order.
.help_option_lines <- function(lines) {
  heads <- which(grepl("^([A-Z][A-Za-z ]* )?[Oo]ptions:$", trimws(lines)))
  is_main <- trimws(lines[heads]) == "Options:"
  ord <- c(heads[is_main], heads[!is_main])
  unlist(lapply(ord, function(i) .help_block_at(lines, i)), use.names = FALSE)
}

# Split a block into entries. A head line has indent 1-6, and the lines
# indented deeper after it are its continuation lines.
.help_entries <- function(block) {
  if (!length(block)) {
    return(list())
  }
  starts <- which(grepl("^ {1,6}\\S", block))
  lapply(seq_along(starts), function(i) {
    last <- if (i < length(starts)) starts[i + 1] - 1 else length(block)
    idx <- setdiff(seq(starts[i], last), starts[i])
    list(raw = block[starts[i]], cont = trimws(block[idx]))
  })
}

# Pull the tags out of an option or command description.
.help_tags <- function(desc) {
  grab <- function(pat) regmatches(desc, gregexpr(pat, desc))[[1]]
  aliases <- trimws(unlist(strsplit(
    gsub("^\\[alias(es)?: |\\]$", "", grab("\\[alias(es)?: [^]]*\\]")), ","
  )))
  choices <- trimws(unlist(strsplit(
    gsub("^\\[possible values: |\\]$", "", grab("\\[possible values: [^]]*\\]")), ","
  )))
  dv <- regmatches(desc, regexpr("\\[default: [^]]*\\]", desc))
  default <- if (length(dv)) trimws(gsub("^\\[default: |\\]$", "", dv)) else NULL
  list(
    desc = .help_join(gsub("\\s*\\[(alias(es)?|default|possible values): [^]]*\\]", "", desc)),
    aliases = aliases,
    choices = choices,
    default = default
  )
}

# --- sections ------------------------------------------------------------

.help_subcommands <- function(block) {
  out <- lapply(.help_entries(block), function(e) {
    h <- trimws(e$raw)
    name <- sub("\\s.*$", "", h)
    d <- sub("^\\S+\\s*", "", h)
    tg <- .help_tags(.help_join(c(d, e$cont)))
    list(name = name, description = tg$desc)
  })
  Filter(function(s) s$name != "help", out)
}

# Arguments entries: label (positional metavar text) and description.
.help_arg_labels <- function(block) {
  lapply(.help_entries(block), function(e) {
    h <- trimws(e$raw)
    sep <- regexpr("\\s{2,}", h)
    if (sep > 0) {
      label <- substr(h, 1, sep - 1)
      d <- substring(h, sep + attr(sep, "match.length"))
    } else {
      label <- h
      d <- ""
    }
    label <- trimws(label)
    tok <- regmatches(label, regexpr("[<[][^]>]*[]>]", label))
    first <- if (length(tok)) tok else label
    list(
      key = .help_key(label),
      first = .help_key(first),
      desc = .help_join(c(d, e$cont))
    )
  })
}

# --- usage line ----------------------------------------------------------

# Returns the positional part of a Usage line (command words, [OPTIONS] and
# required options removed) and the required option flags, or NULL for a
# group parent (`terrio <COMMAND>`), which has no arguments. `nargs_of` maps
# each option flag to its value count, so a bare `--flag <META>` removes
# exactly its own metavars and not the positionals after it.
.help_usage_tail <- function(usage, nargs_of) {
  if (grepl("<COMMAND>", usage, fixed = TRUE)) {
    return(NULL)
  }
  s <- sub("^terrio\\s*", "", usage)
  s <- sub("^([a-z0-9_-]+\\s+)*", "", paste(s, " "))
  s <- gsub("\\[OPTIONS\\]", " ", s)
  flags <- unique(trimws(
    regmatches(s, gregexpr("(^|\\s)-{1,2}[A-Za-z][A-Za-z0-9-]*", s))[[1]]
  ))
  for (f in flags) {
    k <- if (f %in% names(nargs_of)) nargs_of[[f]] else 0L
    s <- gsub(paste0("(^|\\s)", f, "(\\s+<[^>]+>){", k, "}(\\s|$)"), " ", s)
  }
  list(s = s, required = flags)
}

# Positional entries from the Usage tail. Adjacent tokens with the same label
# merge into one entry, so `<PATHS> <PATHS>...` becomes one repeatable `paths`.
.help_positionals <- function(s, arg_labels) {
  toks <- regmatches(s, gregexpr("[<[][^]>]*[]>](\\.\\.\\.)?", s))[[1]]
  if (!length(toks)) {
    return(list())
  }
  opt <- startsWith(toks, "[")
  var <- grepl("\\.\\.\\.$", toks)
  label <- trimws(gsub("[][<>]", "", gsub("\\.\\.\\.", "", toks)))
  key <- .help_key(label)
  runs <- split(seq_along(toks), cumsum(c(TRUE, key[-1] != key[-length(key)])))

  unname(Map(function(idx, k) {
    first <- idx[1]
    rep <- any(var[idx])
    n_req <- sum(!opt[idx])
    name <- key[first]
    raw <- paste(toks[idx], collapse = " ")
    hit <- Filter(function(a) a$key == .help_key(raw), arg_labels)
    if (!length(hit)) {
      hit <- Filter(function(a) a$first == name, arg_labels)
    }
    list(
      name = name,
      flag = NULL,
      aliases = list(),
      type = "string",
      geo_type = "string",
      access_mode = "read_only",
      create_when_arg_present = NULL,
      update_when_arg_present = list(),
      description = if (length(hit)) hit[[1]]$desc else "",
      required = n_req > 0,
      positional = TRUE,
      position = k - 1L,
      nargs = 1L,
      repeatable = rep,
      min_count = as.integer(n_req),
      max_count = if (rep) 2147483647L else 1L,
      metavar = label[first],
      default_value = NULL,
      choices = list()
    )
  }, runs, seq_along(runs)))
}

# Option entries from the Options block.
.help_options <- function(block) {
  out <- list()
  for (e in .help_entries(block)) {
    g <- regmatches(e$raw, regexec(
      "^\\s{1,6}(-([A-Za-z]), )?--([A-Za-z0-9][A-Za-z0-9-]*)(.*)$", e$raw
    ))[[1]]
    if (length(g)) {
      short <- if (nzchar(g[3])) paste0("-", g[3]) else NULL
      flag <- paste0("--", g[4])
      rest <- g[5]
    } else {
      g <- regmatches(e$raw, regexec("^\\s{1,6}-([A-Za-z])(.*)$", e$raw))[[1]]
      if (!length(g)) {
        next
      }
      short <- paste0("-", g[2])
      flag <- short
      rest <- g[3]
    }
    x <- sub("^\\s+", "", rest)
    head <- x
    d <- ""
    if (startsWith(x, "<") || startsWith(x, "[")) {
      sep <- regexpr("\\s{2,}", x)
      if (sep > 0) {
        head <- substr(x, 1, sep - 1)
        d <- substring(x, sep + attr(sep, "match.length"))
      } else {
        head <- x
      }
    } else {
      head <- ""
      d <- x
    }
    head <- trimws(head)
    meta <- regmatches(head, gregexpr("<[^>]+>", head))[[1]]
    nargs <- length(meta)
    metavar <- if (nargs) paste(gsub("[<>]", "", meta), collapse = " ") else NULL
    tg <- .help_tags(.help_join(c(d, e$cont)))
    dflt <- tg$default
    type <- if (!nargs) {
      "boolean"
    } else if (!is.null(dflt) && grepl("^-?[0-9]+$", dflt)) {
      "integer"
    } else if (!is.null(dflt) &&
      grepl("^-?([0-9]+\\.?[0-9]*|\\.[0-9]+)([eE][-+]?[0-9]+)?$", dflt)) {
      "real"
    } else {
      "string"
    }
    out[[length(out) + 1]] <- list(
      name = gsub("-", "_", sub("^-+", "", flag)),
      flag = flag,
      aliases = as.list(unique(c(short, flag, tg$aliases))),
      type = type,
      geo_type = type,
      access_mode = "none",
      create_when_arg_present = NULL,
      update_when_arg_present = list(),
      description = tg$desc,
      required = FALSE,
      positional = FALSE,
      position = NULL,
      nargs = as.integer(nargs),
      repeatable = FALSE,
      min_count = 0L,
      max_count = 1L,
      metavar = metavar,
      default_value = dflt,
      choices = as.list(tg$choices)
    )
  }
  Filter(function(o) !(o$flag %in% c("--help", "--version")), out)
}

# All arguments of one command: positionals first, then options.
.help_args <- function(usage, arguments_block, options_block) {
  opts <- .help_options(options_block)
  nargs_of <- list()
  for (o in opts) {
    nargs_of[[o$flag]] <- o$nargs
  }
  usage_tail <- .help_usage_tail(usage, nargs_of)
  if (is.null(usage_tail)) {
    return(list())
  }
  positionals <- .help_positionals(usage_tail$s, .help_arg_labels(arguments_block))
  options <- lapply(opts, function(o) {
    if (o$flag %in% usage_tail$required) {
      o$required <- TRUE
      o$min_count <- 1L
    }
    o
  })
  .help_fix_names(c(positionals, options))
}

# R-safe and unique names: reserved words get `_`, duplicates get `_<n>`.
.help_fix_names <- function(args) {
  reserved <- c(
    "if", "else", "repeat", "while", "function", "for", "next", "break",
    "TRUE", "FALSE", "NULL", "Inf", "NaN", "NA", "NA_integer_", "NA_real_",
    "NA_character_", "NA_complex_", "in"
  )
  if (!length(args)) {
    return(args)
  }
  nm <- vapply(args, function(a) a$name, character(1))
  nm <- ifelse(nm %in% reserved, paste0(nm, "_"), nm)
  nm <- make.unique(nm, sep = "_")
  for (i in seq_along(args)) {
    args[[i]]$name <- nm[i]
  }
  args
}
