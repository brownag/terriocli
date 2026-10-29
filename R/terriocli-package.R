#' terriocli: R Interface and Agent-Safe Pipeline Engine for 'terrio'
#'
#' @keywords internal
#'
#' @section Options:
#' Session options that control terriocli. Set them with `options()`, or
#' persist them in `.Rprofile`.
#'
#' \describe{
#'   \item{`terriocli.terrio_bin`}{Path to the terrio executable. Checked
#'     before `TERRIO_BIN`, the `PATH`, and the cache directory. Set by
#'     `terrio_install(method = "pip")`. Default: unset.}
#'   \item{`terriocli.spec_path`}{Path to the terrio usage spec JSON. Default:
#'     the bundled `inst/specs/terrio_usage.json`.}
#'   \item{`terriocli.allow_in_place`}{Permit in-place mutation of existing
#'     datasets (`.allow_update`). Default: `FALSE`.}
#'   \item{`terriocli.allow_overwrite`}{Permit replacing existing outputs
#'     (`.overwrite`). Default: `FALSE`.}
#'   \item{`terriocli.backup_on_write`}{Back up in-place targets before they
#'     change (`.backup`). Default: `FALSE`.}
#' }
"_PACKAGE"
