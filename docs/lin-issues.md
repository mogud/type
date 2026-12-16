# Lin 使用记录与复测

2026-12-16 在 Windows x64（系统代码页 936）对照官方 0.9.1 和 [0.10.0](https://github.com/mogud/lin/releases/tag/0.10.0)。**四项在 0.9.1 均可复现，0.10.0 均已修复。** 下文保留旧版表现和最小样例。两个编译器的 `lin.exe` SHA-256 前 16 位依次为 `1c49bffad9de1204` 和 `cbf0427986ff2367`。

| 问题 | 0.10.0 实测 |
| --- | --- |
| 1. `@Embed` 格式化 | 两次格式化均无占位符，运行输出 `hello` |
| 2. `os.Args()` | 中文、空格和 🚀 均保留，字符串相等且 UTF-8 有效 |
| 3. `fs.ReadText` | 源码内的 Unicode 和 ASCII 路径均读出 `test`，与上一项合计四行 `true` |
| 4. 字符串 `+=` | 严格检查通过，运行输出 `ab`，退出 0 |

复现命令从本项目根目录执行，`just setup` 现在安装 0.10.0。

## 1. 格式化会把嵌入资源的内部占位符写入源码

在 `.lin/tmp/embed.lin` 写入以下内容，旁边的 `hello.txt` 写入 `hello`。

```lin
@Embed("hello.txt")
const CODE: String

pub fun Main() { Println(CODE) }
```

执行 `./.lin/bin/lin.exe fmt -w .lin/tmp/embed.lin` 后，第二行变为 `const CODE: String = __lin_embed_placeholder`。应保留省略初始化式的写法。实测改写后仍然能读取嵌入的内容，问题在格式化输出。

0.10.0 的 `just fmt` 已恢复处理所有 `embedded.lin`，包括[插画](../src/assets/embedded.lin)和[课程](../src/course/embedded.lin)。

## 2–3. Windows 参数与文件接口分别出现 Unicode 路径问题

- 第二项是 `std.os.Args()` 返回的路径与原始参数不同。
- 第三项是 `std.fs.ReadText()` 无法读取含中文和补充平面字符的文件名。

这两项可以共同复现。把下列 UTF-8 文件保存为 `.lin/tmp/encoding.lin`。

```lin
import std.strings
import std.fs
import std.os

pub fun Main() {
    let f = ".lin/tmp/星际 🚀.txt"
    let args = os.Args()
    Println(args[1] == f)
    Println(args[1].IsValidUtf8())
    Println(fs.ReadText(f) == "test")
    Println(fs.ReadText(".lin/tmp/test.txt") == "test")
}
```

```powershell
[IO.File]::WriteAllText((Join-Path $PWD '.lin/tmp/星际 🚀.txt'), 'test', [Text.UTF8Encoding]::new($false))
Copy-Item -LiteralPath '.lin/tmp/星际 🚀.txt' -Destination '.lin/tmp/test.txt'
./.lin/bin/lin.exe build .lin/tmp/encoding.lin -o .lin/tmp/encoding.exe
./.lin/tmp/encoding.exe '.lin/tmp/星际 🚀.txt'
```

期望四行都为 `true`。0.9.1 依次得到 `false false false true`。文件读取使用源码字面量，已排除第二项异常对第三项的干扰。其他代码页环境可能有不同结果。

[入口](../src/main.lin) 已改用 `std.os.Args()`。[文件接口](../src/platform/files.lin) 保留读取上限和同目录原子替换，避免超大外部文件与写入中断影响存档。[UnicodePaths](../src/platform/text_test.lin) 在同一临时路径交替使用项目接口与 `std.fs` 写入、读取，并验证读取上限。

## 4. 字符串复合赋值通过检查，Windows 原生产物访问冲突

把以下最小样例保存为 `.lin/tmp/add1.lin`。

```lin
pub fun Main() {
    var s = "a"
    s += "b"
    Println(s)
}
```

```powershell
./.lin/bin/lin.exe check --deny-warnings .lin/tmp/add1.lin
./.lin/bin/lin.exe run .lin/tmp/add1.lin
$LASTEXITCODE
```

0.9.1 检查通过，运行退出码为 `-1073741819`，即 `0xC0000005`。如果语言支持字符串复合赋值，预期输出 `ab`。如果不支持，预期给出编译诊断。旧版可用 `s = s + "b"` 或 `StringBuilder` 绕过。[成长报告](../src/view/report.lin) 已恢复用 `+=` 拼接建议键名，导出的报告与原图逐字节一致。

## 使用注意：整数 match 中的裸标识符

`match id { BACK => ... }` 中的 `BACK` 会绑定值。在 0.9.1 与 0.10.0 中，设置 `const BACK: I64 = 1`、传入 `id = 2` 都会进入该分支。项目中改用 `_ if id == BACK => ...`。这是应用代码对模式语义的误用，单列备忘，不计作编译器缺陷。
