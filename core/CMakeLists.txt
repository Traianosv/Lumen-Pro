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

add_library(lumen_core STATIC src/lumen.cpp)
target_include_directories(lumen_core PUBLIC include PRIVATE src)
target_compile_options(lumen_core PRIVATE -Wall -Wextra -Wpedantic -Werror)

enable_testing()
add_executable(lumen_abi_test tests/abi_test.cpp)
target_link_libraries(lumen_abi_test PRIVATE lumen_core)
add_test(NAME lumen_abi_test COMMAND lumen_abi_test)
