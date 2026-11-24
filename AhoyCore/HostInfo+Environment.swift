import Foundation
import Darwin

public extension HostInfo {
    static func from(environment: [String: String], tty: String?) -> HostInfo {
        func value(_ key: String) -> String? {
            guard let v = environment[key], !v.isEmpty else { return nil }
            return v
        }
        return HostInfo(entrypoint: value("CLAUDE_CODE_ENTRYPOINT"),
                        termProgram: value("TERM_PROGRAM"),
                        itermSessionId: value("ITERM_SESSION_ID"),
                        tmuxPane: value("TMUX_PANE"),
                        tty: tty,
                        hostSessionId: value("CLAUDE_CODE_HOST_SESSION_ID"),
                        bundleId: value("__CFBundleIdentifier"),
                        // TMUX is "socket,pid,index".
                        tmuxSocket: value("TMUX")?.split(separator: ",").first.map(String.init))
    }
}

/// The controlling terminal of the parent process (Claude Code), e.g. "/dev/ttys003".
/// Uses sysctl rather than spawning `ps`, to keep the hook fast.
public func parentTTY() -> String? {
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getppid()]
    guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
    let device = info.kp_eproc.e_tdev
    guard device != -1, let name = devname(device, S_IFCHR) else { return nil }
    let tty = String(cString: name)
    return tty == "??" ? nil : "/dev/\(tty)"
}
