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

/// The terminal Claude Code runs in, e.g. "/dev/ttys003". Claude Code runs hooks through a
/// detached shell with no terminal, so walk up to the first ancestor that has one.
/// Uses sysctl rather than spawning `ps`, to keep the hook fast.
public func parentTTY() -> String? {
    ancestorTTY(from: getppid(), lookup: processEntry)
}

public func ancestorTTY(from pid: pid_t, lookup: (pid_t) -> (parent: pid_t, tty: String?)?) -> String? {
    var current = pid
    var visited: Set<pid_t> = []
    while current > 1, visited.insert(current).inserted, let entry = lookup(current) {
        if let tty = entry.tty { return tty }
        current = entry.parent
    }
    return nil
}

private func processEntry(_ pid: pid_t) -> (parent: pid_t, tty: String?)? {
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
    guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
    let device = info.kp_eproc.e_tdev
    var tty: String?
    if device != -1, let name = devname(device, S_IFCHR) {
        let value = String(cString: name)
        if value != "??" { tty = "/dev/\(value)" }
    }
    return (parent: info.kp_eproc.e_ppid, tty: tty)
}
