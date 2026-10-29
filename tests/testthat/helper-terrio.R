# Skip the test unless TERRIO_BIN points at an executable file.
skip_if_no_terrio <- function() {
  bin <- Sys.getenv("TERRIO_BIN", unset = "")
  if (!nzchar(bin) || !file.exists(bin) || dir.exists(bin) ||
      file.access(bin, 1) != 0) {
    testthat::skip("TERRIO_BIN is not set to an executable terrio binary")
  }
  invisible(bin)
}
