#pragma once
#include "host.hpp"

#include <format>
#include <string>
#include <string_view>
#include <utility>

namespace gyro4all {

// Game-thread notices follow the language selected in the settings panel.
template <typename... Args>
std::wstring notice_text(std::wformat_string<Args...> en, std::wformat_string<Args...> ru, Args&&... args) {
    return std::format(std::string_view(host::ui_language()) == "ru" ? ru : en, std::forward<Args>(args)...);
}

}  // namespace gyro4all
