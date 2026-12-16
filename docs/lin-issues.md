# Lin 0.9.1 使用记录

以下结果来自 Windows x64 官方 Release。所有规避都在 TypeQuest 内，未修改 Lin。复现命令均从本项目根目录执行，使用 `just setup` 安装的工具链。

## 1. 格式化会把嵌入资源的内部占位符写入源码

在 `.lin/tmp/embed.lin` 写入以下内容，旁边放一个非空的 `hello.txt`。

```lin
@Embed("hello.txt")
const CODE: String

pub fun Main() { Println(CODE) }
```

执行 `./.lin/bin/lin.exe fmt -w .lin/tmp/embed.lin` 后，第二行变为 `const CODE: String = __lin_embed_placeholder`。应保留省略初始化式的写法。实测改写后仍然能读取嵌入的内容，问题在格式化输出。

项目将声明集中放在名为 `embedded.lin` 的小文件里，`just fmt` 跳过这些文件。请避免对整个仓库运行 `lin fmt -w`。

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

期望四行都为 `true`。本机依次得到 `false false false true`。文件读取使用源码字面量，已排除第二项异常对第三项的干扰。其他代码页环境可能有不同结果。

项目用 `GetCommandLineW` 和 `CommandLineToArgvW` 获取参数，使用 `CreateFileW` 等宽字符接口处理路径。在系统边界完成 UTF-16 与 UTF-8 转换，内部沿用 Lin 的 String。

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

检查通过，运行退出码为 `-1073741819`，即 `0xC0000005`。如果语言支持字符串复合赋值，预期输出 `ab`。如果不支持，预期给出编译诊断。应用的成长报告拼接建议键名时复现，改用 `s = s + "b"` 或 `StringBuilder` 可绕过。

## 使用注意：整数 match 中的裸标识符

`match id { BACK => ... }` 中的 `BACK` 会绑定值。即使同一模块有同名整型常量，仍会进入该分支。项目中改用 `_ if id == BACK => ...`。这是应用代码对模式语义的误用，单列备忘，不计作编译器缺陷。
