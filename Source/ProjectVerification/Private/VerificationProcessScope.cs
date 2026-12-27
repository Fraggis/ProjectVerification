using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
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

        protected override bool ReleaseHandle() { return CloseHandle(handle); }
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
