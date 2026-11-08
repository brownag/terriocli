fx <- function(name) fixture_spec()$commands[[name]]

make_files <- function(...) {
  paths <- c(...)
  file.create(paths)
  paths
}

test_that("missing read-only input errors with the missing-input class", {
  d <- withr::local_tempdir()
  missing <- file.path(d, "missing.tif")
  expect_error(
    validate_access_intent(fx("translate"), list(input = missing, output = file.path(d, "o.tif"))),
    class = "terriocli_missing_input_error"
  )
})

test_that("vector values are checked elementwise", {
  d <- withr::local_tempdir()
  ok <- make_files(file.path(d, "a.tif"))
  missing <- file.path(d, "b.tif")
  expect_error(
    validate_access_intent(fx("translate"), list(input = c(ok, missing), output = file.path(d, "o.tif"))),
    class = "terriocli_missing_input_error"
  )
})

test_that("existing create_or_overwrite output is refused, then allowed with overwrite = TRUE", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  out <- make_files(file.path(d, "out.tif"))
  args <- list(input = in_file, output = out)
  expect_error(
    validate_access_intent(fx("translate"), args),
    class = "terriocli_overwrite_error",
    regexp = "\\.overwrite = TRUE"
  )
  expect_no_error(validate_access_intent(fx("translate"), args, overwrite = TRUE))
})

test_that("new create_or_overwrite output passes", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  expect_no_error(validate_access_intent(fx("translate"), list(input = in_file, output = file.path(d, "new.tif"))))
})

test_that("remote create_or_overwrite output gives a warning, not an error", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  expect_warning(
    validate_access_intent(fx("translate"), list(input = in_file, output = "s3://b/out.tif")),
    regexp = "remote"
  )
})

test_that("update-raster output is refused, then allowed with allow_update = TRUE", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  out <- make_files(file.path(d, "dest.tif"))
  args <- list(input = in_file, output = out)
  expect_error(
    validate_access_intent(fx("update-raster"), args),
    class = "terriocli_in_place_error",
    regexp = "Command 'terrio update-raster' mutates .* in-place \\(OF_UPDATE equivalent; idempotent = TRUE\\)"
  )
  expect_no_error(validate_access_intent(fx("update-raster"), args, allow_update = TRUE))
})

test_that("in-place target must exist", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  expect_error(
    validate_access_intent(fx("update-raster"), list(input = in_file, output = file.path(d, "gone.tif")),
                           allow_update = TRUE),
    class = "terriocli_missing_input_error"
  )
})

test_that("rename-layer without output is refused, with output passes", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.gpkg"))
  expect_error(
    validate_access_intent(fx("rename-layer"), list(input = in_file)),
    class = "terriocli_in_place_error"
  )
  expect_no_error(
    validate_access_intent(fx("rename-layer"), list(input = in_file, output = file.path(d, "new.gpkg")))
  )
})

test_that("convert append = TRUE on existing output requires allow_update", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.gpkg"))
  out <- make_files(file.path(d, "out.gpkg"))
  args <- list(input = in_file, output = out, append = TRUE)
  expect_error(validate_access_intent(fx("convert"), args), class = "terriocli_in_place_error")
  expect_no_error(validate_access_intent(fx("convert"), args, allow_update = TRUE))
})

test_that("convert append = TRUE to a nonexistent output creates it, with no options set", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.gpkg"))
  args <- list(input = in_file, output = file.path(d, "new.gpkg"), append = TRUE)
  expect_no_error(validate_access_intent(fx("convert"), args))
})

test_that("convert overwrite = TRUE resolves to in-place, not overwrite refusal", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.gpkg"))
  out <- make_files(file.path(d, "out.gpkg"))
  args <- list(input = in_file, output = out, overwrite = TRUE)
  expect_error(validate_access_intent(fx("convert"), args), class = "terriocli_in_place_error")
})

test_that("vsi delete is gated by allow_update", {
  d <- withr::local_tempdir()
  target <- make_files(file.path(d, "victim.tif"))
  expect_error(
    validate_access_intent(fx("vsi delete"), list(path = target)),
    class = "terriocli_in_place_error",
    regexp = "terrio vsi delete"
  )
  expect_no_error(validate_access_intent(fx("vsi delete"), list(path = target), allow_update = TRUE))
})

test_that("remote s3 input skips the existence check", {
  expect_no_error(validate_access_intent(fx("info"), list(input = "s3://b/x.tif")))
})

test_that("archive member paths check existence of the part before '!'", {
  d <- withr::local_tempdir()
  expect_error(
    validate_access_intent(fx("info"), list(input = file.path(d, "missing.zip!member.tif"))),
    class = "terriocli_missing_input_error"
  )
  make_files(file.path(d, "present.zip"))
  expect_no_error(validate_access_intent(fx("info"), list(input = file.path(d, "present.zip!member.tif"))))
})

test_that("options supply the defaults", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  out <- make_files(file.path(d, "dest.tif"))
  withr::local_options(terriocli.allow_in_place = TRUE)
  expect_no_error(validate_access_intent(fx("update-raster"), list(input = in_file, output = out)))
})

test_that("backup copies the target and existing sidecars", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  out <- make_files(file.path(d, "dest.tif"))
  make_files(file.path(d, "dest.tif.ovr"), file.path(d, "dest.tif.aux.xml"))
  r <- validate_access_intent(fx("update-raster"), list(input = in_file, output = out),
                              allow_update = TRUE, backup = TRUE)
  expect_true(r$ok)
  expect_length(r$backups, 3)
  expect_true(all(file.exists(r$backups)))
  expect_true(all(grepl("^dest\\.tif(\\.ovr|\\.aux\\.xml)?\\.bak-", basename(r$backups))))
})

test_that("backing up the same file twice gives two distinct backups", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  out <- make_files(file.path(d, "dest.tif"))
  args <- list(input = in_file, output = out)
  r1 <- validate_access_intent(fx("update-raster"), args, allow_update = TRUE, backup = TRUE)
  r2 <- validate_access_intent(fx("update-raster"), args, allow_update = TRUE, backup = TRUE)
  expect_length(r1$backups, 1)
  expect_length(r2$backups, 1)
  expect_false(identical(r1$backups, r2$backups))
  expect_true(all(file.exists(c(r1$backups, r2$backups))))
})

test_that("a backup never overwrites a pre-existing file with the same timestamp", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  out <- make_files(file.path(d, "dest.tif"))
  ts <- format(Sys.time(), "%Y%m%d%H%M%S")
  pre <- make_files(file.path(d, paste0("dest.tif.bak-", ts)))
  writeLines("keep me", pre)
  r <- validate_access_intent(fx("update-raster"), list(input = in_file, output = out),
                              allow_update = TRUE, backup = TRUE)
  expect_false(r$backups %in% pre)
  expect_equal(readLines(pre), "keep me")
  expect_true(file.exists(r$backups))
})

test_that("vsi delete is not backed up even when backup = TRUE", {
  d <- withr::local_tempdir()
  target <- make_files(file.path(d, "victim.tif"))
  r <- validate_access_intent(fx("vsi delete"), list(path = target), allow_update = TRUE, backup = TRUE)
  expect_length(r$backups, 0)
})

test_that("a second lock on the same target is refused unless break_lock = TRUE", {
  d <- withr::local_tempdir()
  target <- make_files(file.path(d, "t.tif"))
  locks <- .acquire_locks(target)
  expect_true(dir.exists(.lock_path(target)))
  expect_error(.acquire_locks(target), class = "terriocli_lock_error",
               regexp = "break_lock = TRUE")
  expect_no_error(.acquire_locks(target, break_lock = TRUE))
  .release_locks(locks)
})

test_that("release removes the lock directory and is silent on missing paths", {
  d <- withr::local_tempdir()
  target <- make_files(file.path(d, "t.tif"))
  locks <- .acquire_locks(target)
  .release_locks(locks)
  expect_false(dir.exists(.lock_path(target)))
  expect_no_error(.release_locks(locks))
})

test_that("a failed partial acquire releases the locks it already took", {
  d <- withr::local_tempdir()
  t1 <- make_files(file.path(d, "a.tif"))
  t2 <- make_files(file.path(d, "b.tif"))
  held <- .acquire_locks(t2)
  expect_error(.acquire_locks(c(t1, t2)), class = "terriocli_lock_error")
  expect_false(dir.exists(.lock_path(t1)))
  .release_locks(held)
})

test_that("lock = TRUE returns the lock paths; default returns none", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  out <- make_files(file.path(d, "dest.tif"))
  args <- list(input = in_file, output = out)
  r0 <- validate_access_intent(fx("update-raster"), args, allow_update = TRUE)
  expect_length(r0$locks, 0)
  r1 <- validate_access_intent(fx("update-raster"), args, allow_update = TRUE, lock = TRUE)
  expect_length(r1$locks, 1)
  expect_true(dir.exists(r1$locks))
  .release_locks(r1$locks)
})

test_that("a failed backup releases the locks it took", {
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  out <- make_files(file.path(d, "dest.tif"))
  testthat::local_mocked_bindings(.backup_targets = function(paths) stop("boom", call. = FALSE))
  expect_error(
    validate_access_intent(fx("update-raster"), list(input = in_file, output = out),
                           allow_update = TRUE, backup = TRUE, lock = TRUE),
    "boom"
  )
  expect_false(dir.exists(.lock_path(out)))
})

test_that("a repeated non-idempotent in-place job is refused unless retry = TRUE", {
  withr::defer(.terrio_run_state$ledger <- NULL)
  .terrio_run_state$ledger <- NULL
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.gpkg"))
  out <- make_files(file.path(d, "out.gpkg"))
  args <- list(input = in_file, output = out, append = TRUE)
  expect_no_error(validate_access_intent(fx("convert"), args, allow_update = TRUE))
  .ledger_record(.job_key(fx("convert"), args))
  expect_error(
    validate_access_intent(fx("convert"), args, allow_update = TRUE),
    class = "terriocli_retry_error",
    regexp = "\\.retry = TRUE"
  )
  expect_no_error(validate_access_intent(fx("convert"), args, allow_update = TRUE, retry = TRUE))
})

test_that("an idempotent command is never refused by the ledger", {
  withr::defer(.terrio_run_state$ledger <- NULL)
  .terrio_run_state$ledger <- NULL
  d <- withr::local_tempdir()
  in_file <- make_files(file.path(d, "in.tif"))
  out <- make_files(file.path(d, "dest.tif"))
  args <- list(input = in_file, output = out)
  .ledger_record(.job_key(fx("update-raster"), args))
  expect_no_error(validate_access_intent(fx("update-raster"), args, allow_update = TRUE))
})

test_that(".backup_targets names each backup by its original file", {
  d <- withr::local_tempdir()
  target <- make_files(file.path(d, "t.tif"))
  writeLines("x", file.path(d, "t.tif.ovr"))
  b <- .backup_targets(target)
  expect_length(b, 2L)
  expect_setequal(names(b), c(target, file.path(d, "t.tif.ovr")))
  expect_true(all(file.exists(unname(b))))
})

test_that(".restore_backups copies each backup back over its original and keeps it", {
  d <- withr::local_tempdir()
  target <- file.path(d, "t.tif")
  writeLines("original", target)
  b <- .backup_targets(target)
  writeLines("garbage", target)
  expect_true(.restore_backups(b))
  expect_equal(readLines(target), "original")
  expect_true(all(file.exists(unname(b))))
})

test_that(".restore_backups with a failed copy stops with terriocli_restore_error and keeps every backup", {
  d <- withr::local_tempdir()
  target <- file.path(d, "t.tif")
  writeLines("original", target)
  b <- .backup_targets(target)
  unlink(unname(b))
  dir.create(unname(b))
  err <- tryCatch(.restore_backups(b), error = function(e) e)
  expect_s3_class(err, "terriocli_restore_error")
  expect_match(conditionMessage(err), target, fixed = TRUE)
  expect_true(all(dir.exists(unname(b))))
})

test_that(".restore_backups with no backups does nothing", {
  expect_true(.restore_backups(character(0)))
})
