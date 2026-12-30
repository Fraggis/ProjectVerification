using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32.SafeHandles;

namespace ProjectVerification
{
    public sealed class VerificationJob : SafeHandleZeroOrMinusOneIsInvalid
    {
        private VerificationJob() : base(true) { }

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern VerificationJob CreateJobObject(IntPtr attributes, IntPtr name);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool AssignProcessToJobObject(VerificationJob job, SafeProcessHandle process);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool TerminateJobObject(VerificationJob job, uint exitCode);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool IsProcessInJob(SafeProcessHandle process, VerificationJob job, out bool member);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool CloseHandle(IntPtr handle);

        [DllImport("kernel32.dll")]
        private static extern IntPtr GetCurrentProcess();

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool DuplicateHandle(IntPtr source, VerificationJob job, SafeProcessHandle target,
            out IntPtr copy, uint access, bool inherit, uint options);

        public static VerificationJob Attach(SafeProcessHandle process)
        {
            var job = CreateJobObject(IntPtr.Zero, IntPtr.Zero);
            if (!job.IsInvalid && AssignProcessToJobObject(job, process) &&
                IsProcessInJob(process, job, out bool member) && member)
                return job;

            var error = new Win32Exception(Marshal.GetLastWin32Error());
            job.Dispose();
            throw error;
        }

        public void Terminate()
        {
            if (!TerminateJobObject(this, 1))
                throw new Win32Exception(Marshal.GetLastWin32Error());
        }

        public long ShareWith(SafeProcessHandle supervisor)
        {
            const uint sameAccess = 2;
            if (!DuplicateHandle(GetCurrentProcess(), this, supervisor, out IntPtr copy, 0, false, sameAccess))
                throw new Win32Exception(Marshal.GetLastWin32Error());
            return copy.ToInt64();
        }

        public static VerificationJob Receive(long remoteHandle)
        {
            var job = new VerificationJob();
            job.SetHandle(new IntPtr(remoteHandle));
            return job;
        }

        internal void EnsureMember(SafeProcessHandle process)
        {
            if (!IsProcessInJob(process, this, out bool member))
                throw new Win32Exception(Marshal.GetLastWin32Error());
            if (!member && !AssignProcessToJobObject(this, process))
                throw new Win32Exception(Marshal.GetLastWin32Error());
            if (!IsProcessInJob(process, this, out member) || !member)
                throw new InvalidOperationException("The native test process did not join the verification job.");
        }

        protected override bool ReleaseHandle() { return CloseHandle(handle); }
    }

    public static class VerificationWindowsProcess
    {
        [StructLayout(LayoutKind.Sequential)]
        private struct StartupInfo
        {
            public int Size;
            public IntPtr Reserved, Desktop, Title;
            public int X, Y, XSize, YSize, XCount, YCount, Fill, Flags;
            public short Show, ReservedSize;
            public IntPtr ReservedBytes, Input, Output, Error;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct ProcessInformation
        {
            public IntPtr Process, Thread;
            public int ProcessId, ThreadId;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern bool CreateProcess(string application, StringBuilder commandLine,
            IntPtr processAttributes, IntPtr threadAttributes, bool inheritHandles, uint flags,
            IntPtr environment, string workingDirectory, ref StartupInfo startup, out ProcessInformation info);

        [DllImport("kernel32.dll")]
        private static extern IntPtr GetStdHandle(int device);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern uint ResumeThread(IntPtr thread);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern uint WaitForSingleObject(SafeProcessHandle process, uint milliseconds);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetExitCodeProcess(SafeProcessHandle process, out int exitCode);

        [DllImport("kernel32.dll")]
        private static extern bool TerminateProcess(SafeProcessHandle process, uint exitCode);

        [DllImport("kernel32.dll")]
        private static extern bool CloseHandle(IntPtr handle);

        // Use the Windows argv convention: double backslashes before a quote
        // or the closing delimiter, and escape literal quotes.
        private static void AppendArgument(StringBuilder command, string argument)
        {
            command.Append('"');
            int slashes = 0;
            foreach (char character in argument)
            {
                if (character == '\\')
                {
                    slashes++;
                    continue;
                }
                command.Append('\\', character == '"' ? slashes * 2 + 1 : slashes);
                command.Append(character);
                slashes = 0;
            }
            command.Append('\\', slashes * 2).Append('"');
        }

        public static int Run(VerificationJob job, string executable, string[] arguments, string directory)
        {
            var command = new StringBuilder();
            AppendArgument(command, executable);
            foreach (string argument in arguments)
            {
                command.Append(' ');
                AppendArgument(command, argument);
            }
            const uint createSuspended = 0x00000004;
            const uint createNoWindow = 0x08000000;
            const int useStdHandles = 0x00000100;
            var startup = new StartupInfo
            {
                Size = Marshal.SizeOf<StartupInfo>(),
                Flags = useStdHandles,
                Input = GetStdHandle(-10),
                Output = GetStdHandle(-11),
                Error = GetStdHandle(-12)
            };
            if (!CreateProcess(executable, command, IntPtr.Zero, IntPtr.Zero, true,
                createSuspended | createNoWindow, IntPtr.Zero, directory, ref startup, out ProcessInformation info))
                throw new Win32Exception(Marshal.GetLastWin32Error());

            using (var process = new SafeProcessHandle(info.Process, true))
            {
                bool exited = false;
                try
                {
                    job.EnsureMember(process);
                    if (ResumeThread(info.Thread) == uint.MaxValue ||
                        WaitForSingleObject(process, uint.MaxValue) != 0 ||
                        !GetExitCodeProcess(process, out int exitCode))
                        throw new Win32Exception(Marshal.GetLastWin32Error());
                    exited = true;
                    return exitCode;
                }
                finally
                {
                    if (!exited) TerminateProcess(process, 2);
                    CloseHandle(info.Thread);
                }
            }
        }
    }

    public static class VerificationProcessGroup
    {
        [DllImport("libc", SetLastError = true)]
        private static extern int setsid();

        [DllImport("libc", SetLastError = true)]
        private static extern int kill(int pid, int signal);

        public static void Start()
        {
            if (setsid() == -1)
                throw new Win32Exception(Marshal.GetLastWin32Error());
        }

        public static void Terminate(int leaderPid)
        {
            const int sigKill = 9;
            const int noSuchProcess = 3;
            if (kill(-leaderPid, sigKill) == -1)
            {
                int error = Marshal.GetLastWin32Error();
                if (error != noSuchProcess)
                    throw new Win32Exception(error);
            }
        }
    }
}
