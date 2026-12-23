# 規格索引

用途：由程式檔找到主要規格，並用 SHA-256 確認程式改過後規格有沒有同步。規範見 [standards/sdd/standard.md](../standards/sdd/standard.md#四specsindexmd-格式與-sha-256)。

雜湊計算：macOS `shasum -a 256 <檔案>`，Linux `sha256sum <檔案>`。檢查：`sh tools/spec-check.sh`。

| 程式檔案路徑 | SHA-256 | 主要規格 |
|---|---|---|
| `kindle/dashboard.koplugin/_meta.lua` | `da4b5ae29fb08c0d91eb87ad86c02175a2328c6c1e6c2553a191b5dce6602f39` | [plugin/spec.md](plugin/spec.md) |
| `kindle/dashboard.koplugin/main.lua` | `83cff2d4b250326287d85adbdd42ade77d3f3c5f20cd035a7b0b9c696ea65188` | [plugin/spec.md](plugin/spec.md) |
| `kindle/dashboard.koplugin/dashboard/agenda.lua` | `3c0a4fbb4d1fc7aab9a764d8f7dcbb1246518e959937fbe8e74e2b70d93b260f` | [agenda/spec.md](agenda/spec.md) |
| `kindle/dashboard.koplugin/dashboard/background.lua` | `199d8b8166cceb659f5cfbbc57a36bd0907714524b54dc7c0260df107dfda958` | [background/spec.md](background/spec.md) |
| `kindle/dashboard.koplugin/dashboard/calendar.lua` | `a787aeb6b3dab9d6ef5d95bd486c9a19e4f01217d0c70113c4ae4ecec13f31a1` | [calendar/spec.md](calendar/spec.md) |
| `kindle/dashboard.koplugin/dashboard/cwa.lua` | `9ad1520284e126d68381376e19b822ba98f300e4102152bda5a5382f90229e7f` | [weather/spec.md](weather/spec.md) |
| `kindle/dashboard.koplugin/dashboard/fetcher.lua` | `95cbae120f7c08c932ff2bea28452c018e98b7823de026e899ec9e87a325d6f6` | [fetcher/spec.md](fetcher/spec.md) |
| `kindle/dashboard.koplugin/dashboard/google.lua` | `dda01b0c7b79992d39deaefd2b0c4de8a209697a16f45ab786390b9633a42f77` | [google/spec.md](google/spec.md) |
| `kindle/dashboard.koplugin/dashboard/http.lua` | `843c4f99fe2df7983b8a099e1f5dbb205b0d71e74f991e2102abc491ce294127` | [http/spec.md](http/spec.md) |
| `kindle/dashboard.koplugin/dashboard/ics.lua` | `a3a12384f6be9471418e48008ac66dbb26771af7bcd2b9d88964ede9c61584f7` | [ics/spec.md](ics/spec.md) |
| `kindle/dashboard.koplugin/dashboard/library.lua` | `c2db4f4da569ef2326024b132dca395e2d30226b230c08d7bc49b0e30d8f1508` | [library/spec.md](library/spec.md) |
| `kindle/dashboard.koplugin/dashboard/location.lua` | `ad2ab337924fa5cef6df3faed737e2982a311ce3fb189b2125d94854a13c875b` | [weather/spec.md](weather/spec.md) |
| `kindle/dashboard.koplugin/dashboard/panel_fetch.lua` | `61ee07662a239fe0a880847dfc58bdafae96779af9532679642b518f5f11effb` | [panel_fetch/spec.md](panel_fetch/spec.md) |
| `kindle/dashboard.koplugin/dashboard/settings.lua` | `1c670d0d64e802f3eb44306b7cdaa332969a93ea4ae0b825fed88c8cab6e8a70` | [settings/spec.md](settings/spec.md) |
| `kindle/dashboard.koplugin/dashboard/store.lua` | `8598ca806e8e5782e29185376e7f40f6aaee851d4f148631efc316e826dab341` | [store/spec.md](store/spec.md) |
| `kindle/dashboard.koplugin/dashboard/tasks.lua` | `17ab81d72641816ea3426139d1a35308be9e954f5bf53ee3467b4fa3924de26c` | [tasks/spec.md](tasks/spec.md) |
| `kindle/dashboard.koplugin/dashboard/ui_draw.lua` | `7ecbeec6976eb64e84039251b753c6f7ecf9cb449da154ea907b934a72e01bec` | [ui_draw/spec.md](ui_draw/spec.md) |
| `kindle/dashboard.koplugin/dashboard/util.lua` | `34fbc0ba8282a5cbdc2caca774330d7b283aeb364017678084d422b111a12815` | [util/spec.md](util/spec.md) |
| `kindle/dashboard.koplugin/dashboard/weather.lua` | `c37ff6dde42a03c4bcb269395537ab08e149c3f7177179c84ad5ae0296c49090` | [weather/spec.md](weather/spec.md) |
| `kindle/dashboard.koplugin/sample/app.lua` | `83ac22667b2acfedcc9aade3bd0a44f1019775fbb55001af3c55fa32f094af31` | [sample/spec.md](sample/spec.md) |
| `kindle/dashboard.koplugin/sample/summary.lua` | `7769397a78020c02455c618404cadbf7b6d4d32406f15574bf8bddfee657d4fb` | [sample/spec.md](sample/spec.md) |
| `kindle/dashboard.koplugin/tools/oauth_setup.lua` | `feeba318e9df7b8cdd9e1beaeb857bfef0a0dabe228037c704a4bfabc91a5d91` | [oauth_setup/spec.md](oauth_setup/spec.md) |
| `tools/_common.sh` | `a433644bc5a601879db7b84c5972a8587dd440cd3cd51a054821be81523a053c` | [tools/spec.md](tools/spec.md) |
| `tools/deploy.sh` | `7724d8928621c63acad0359e4226dabe245e90effa8a917f31067103eab36b08` | [tools/spec.md](tools/spec.md) |
| `tools/fetch-fonts.sh` | `7bdc03d98d4553b72b99a578d05bac2fa3918336ffa20269336142647c0592a2` | [tools/spec.md](tools/spec.md) |
| `tools/google-auth.sh` | `3c6be677957333a41d9c49d33cc9c9127c4c4c958d88dcec0722e3fbff592a3d` | [oauth_setup/spec.md](oauth_setup/spec.md) |
| `tools/kor-restart.sh` | `d51dcde6fca4abb40a4d5a606a37a5a89d138faee888fcfd0d74bd259af07d12` | [tools/spec.md](tools/spec.md) |
| `tools/screenshot.sh` | `459635f55a4c19cc64d53f890c8fd9fa2550a1de491a0f3f42043eda53601b66` | [tools/spec.md](tools/spec.md) |
| `tools/spec-check.sh` | `777603108ea7f8c29965ead6471c2601b784374b9101569ee2c4f32205922639` | [tools/spec.md](tools/spec.md) |
| `tools/weather-setup.sh` | `2f32cfcaba19aa00bda5dbd2d7dc5d1043f7681b3cfd826ede93aad14ae9d08e` | [tools/spec.md](tools/spec.md) |
| `tools/data-examples.lua` | `5c22d926b5d186d279f8de7a4341342f453688dcdf56f8479d025b7a81e0704f` | [tools/spec.md](tools/spec.md) |
