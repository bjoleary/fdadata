fake_command <- function(dir, body) {
  path <- file.path(dir, "fake-fetch")
  writeLines(c("#!/bin/sh", body), path)
  Sys.chmod(path, "755")
  path
}

with_fetch_env <- function(value, code) {
  old <- Sys.getenv("FDADATA_FETCH_COMMAND", unset = NA)
  on.exit(
    if (is.na(old)) {
      Sys.unsetenv("FDADATA_FETCH_COMMAND")
    } else {
      Sys.setenv(FDADATA_FETCH_COMMAND = old)
    }
  )
  Sys.setenv(FDADATA_FETCH_COMMAND = value)
  code
}

real_zip <- function(dir) {
  skip_if(Sys.which("zip") == "")
  source <- file.path(dir, "source")
  dir.create(source)
  writeLines("KNUMBER", file.path(source, "pmn7680.txt"))
  zip <- file.path(normalizePath(dir), "fixture.zip")
  utils::zip(zip, file.path(source, "pmn7680.txt"), flags = "-qj")
  zip
}

test_that("a configured fetch command gets each file over https", {
  skip_on_os("windows")
  dir <- tempfile("fetch")
  dir.create(dir)
  zip <- real_zip(dir)
  log <- file.path(dir, "args")
  command <- fake_command(
    dir,
    c(
      sprintf("printf '%%s\\n' \"$*\" >> '%s'", log),
      sprintf("cp '%s' \"$4\"", zip)
    )
  )
  target <- paste0(dir, "/data/")

  testthat::local_mocked_bindings(
    curl_download = function(...) stop("direct request"),
    .package = "curl"
  )
  result <- with_fetch_env(
    paste(command, "first-word"),
    download_generic("pmn7680", file.path(dir, "accessed.txt"), target)
  )

  expect_true(result)
  expect_true(file.exists(paste0(target, "pmn7680.txt")))
  expect_equal(
    readLines(log),
    paste(
      "first-word https://www.accessdata.fda.gov/premarket/ftparea/pmn7680.zip",
      "--out", paste0(target, "pmn7680.zip")
    )
  )
})

test_that("a failed fetch command stops, names its status and leaves no file", {
  skip_on_os("windows")
  dir <- tempfile("fetch")
  dir.create(dir)
  command <- fake_command(dir, c("printf partial > \"$3\"", "exit 71"))
  target <- paste0(dir, "/data/")

  testthat::local_mocked_bindings(
    curl_download = function(...) stop("direct request"),
    .package = "curl"
  )
  expect_error(
    with_fetch_env(
      command,
      download_generic("pmn7680", file.path(dir, "accessed.txt"), target)
    ),
    "exited 71"
  )
  expect_false(file.exists(paste0(target, "pmn7680.zip")))
})

test_that("without a fetch command the file is downloaded with curl", {
  dir <- tempfile("fetch")
  dir.create(dir)
  zip <- real_zip(dir)
  seen <- NULL
  testthat::local_mocked_bindings(
    curl_download = function(url, destfile, ...) {
      seen <<- url
      file.copy(zip, destfile)
    },
    .package = "curl"
  )
  result <- with_fetch_env(
    "  ",
    download_generic(
      "pmn7680", file.path(dir, "accessed.txt"), paste0(dir, "/data/")
    )
  )
  expect_true(result)
  expect_equal(
    seen, "http://www.accessdata.fda.gov/premarket/ftparea/pmn7680.zip"
  )
})

test_that("a command that succeeds without writing the file is a failure", {
  skip_on_os("windows")
  dir <- tempfile("fetch")
  dir.create(dir)
  command <- fake_command(dir, "exit 0")

  expect_error(
    with_fetch_env(
      command,
      download_generic(
        "pmn7680", file.path(dir, "accessed.txt"), paste0(dir, "/data/")
      )
    ),
    "wrote no file"
  )
})

test_that("a failed fetch command fails a data refresh", {
  skip_on_os("windows")
  dir <- tempfile("fetch")
  dir.create(dir)
  command <- fake_command(dir, "exit 69")

  testthat::local_mocked_bindings(
    curl_download = function(...) stop("direct request"),
    .package = "curl"
  )
  output <- capture.output(
    expect_error(
      suppressWarnings(
        with_fetch_env(
          command,
          etl_procodes(
            refresh_data = TRUE, download_directory = paste0(dir, "/")
          )
        )
      )
    ),
    type = "message"
  )
  expect_match(paste(output, collapse = "\n"), "exited 69")
})
