cmake_minimum_required(VERSION 3.24)
project(lumen_core VERSION 0.1.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

option(LUMEN_SANITIZER "Build with a sanitizer: address or thread" "")

if(LUMEN_SANITIZER)
  add_compile_options(-fsanitize=${LUMEN_SANITIZER} -fno-omit-frame-pointer -g)
  add_link_options(-fsanitize=${LUMEN_SANITIZER})
endif()

set(LUMEN_WARNINGS -Wall -Wextra -Wpedantic -Werror)

# --- Engine -------------------------------------------------------------------
add_library(lumen_core STATIC
  src/lumen.cpp
  src/color/color.cpp
)
target_include_directories(lumen_core PUBLIC include src)
target_compile_options(lumen_core PRIVATE ${LUMEN_WARNINGS})

# --- Test tooling: golden-image and performance harness (playbook 1.3) --------
add_library(lumen_golden_lib STATIC
  tools/golden/image_io.cpp
  tools/golden/compare.cpp
  tools/golden/render.cpp
)
target_include_directories(lumen_golden_lib PUBLIC tools)
target_link_libraries(lumen_golden_lib PUBLIC lumen_core)
target_compile_options(lumen_golden_lib PRIVATE ${LUMEN_WARNINGS})

add_executable(lumen_golden tools/lumen_golden.cpp)
target_link_libraries(lumen_golden PRIVATE lumen_golden_lib)
target_compile_options(lumen_golden PRIVATE ${LUMEN_WARNINGS})

add_executable(lumen_perf tools/lumen_perf.cpp)
target_link_libraries(lumen_perf PRIVATE lumen_core)
target_compile_options(lumen_perf PRIVATE ${LUMEN_WARNINGS})

# --- Tests ----------------------------------------------------------------------
enable_testing()
foreach(name abi_test color_test golden_test)
  add_executable(lumen_${name} tests/${name}.cpp)
  target_link_libraries(lumen_${name} PRIVATE lumen_golden_lib)
  target_include_directories(lumen_${name} PRIVATE tests)
  add_test(NAME lumen_${name} COMMAND lumen_${name})
endforeach()
