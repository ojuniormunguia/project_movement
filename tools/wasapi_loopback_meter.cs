using System;
using System.Diagnostics;
using System.Globalization;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace AmbrosiaLoopbackMeter
{
    static class Program
    {
        // Core Audio COM GUIDs
        static readonly Guid CLSID_MMDeviceEnumerator = new Guid("BCDE0395-E52F-467C-8E3D-C4579291692E");
        static readonly Guid IID_IAudioClient = new Guid("1CB9AD4C-DBFA-4c32-B178-C2F568A703B2");
        static readonly Guid IID_IAudioCaptureClient = new Guid("C8ADBD64-E71E-48a0-A4DE-185C395CD317");

        const int eRender = 0;
        const int eConsole = 0;
        const int CLSCTX_ALL = 23;
        const int AUDCLNT_SHAREMODE_SHARED = 0;
        const uint AUDCLNT_STREAMFLAGS_LOOPBACK = 0x00020000;
        const int AUDCLNT_BUFFERFLAGS_SILENT = 0x2;
        const int AUDCLNT_E_DEVICE_INVALIDATED = unchecked((int)0x88890004);
        const ushort WAVE_FORMAT_PCM = 1;
        const ushort WAVE_FORMAT_IEEE_FLOAT = 3;
        const ushort WAVE_FORMAT_EXTENSIBLE = 0xFFFE;
        static readonly Guid KSDATAFORMAT_SUBTYPE_IEEE_FLOAT = new Guid("00000003-0000-0010-8000-00aa00389b71");

        [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IMMDeviceEnumerator
        {
            int EnumAudioEndpoints(int dataFlow, int dwStateMask, out IntPtr ppDevices);
            int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice ppEndpoint);
        }

        [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IMMDevice
        {
            int Activate(ref Guid iid, int dwClsCtx, IntPtr pActivationParams, [MarshalAs(UnmanagedType.IUnknown)] out object ppInterface);
        }

        [ComImport, Guid("1CB9AD4C-DBFA-4c32-B178-C2F568A703B2"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IAudioClient
        {
            int Initialize(int ShareMode, uint StreamFlags, long hnsBufferDuration, long hnsPeriodicity, IntPtr pFormat, IntPtr AudioSessionGuid);
            int GetBufferSize(out uint pNumBufferFrames);
            int GetStreamLatency(out long phnsLatency);
            int GetCurrentPadding(out uint pNumPaddingFrames);
            int IsFormatSupported(int ShareMode, IntPtr pFormat, out IntPtr ppClosestMatch);
            int GetMixFormat(out IntPtr ppDeviceFormat);
            int GetDevicePeriod(out long phnsDefaultDevicePeriod, out long phnsMinimumDevicePeriod);
            int Start();
            int Stop();
            int Reset();
            int SetEventHandle(IntPtr eventHandle);
            int GetService(ref Guid riid, [MarshalAs(UnmanagedType.IUnknown)] out object ppv);
        }

        [ComImport, Guid("C8ADBD64-E71E-48a0-A4DE-185C395CD317"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IAudioCaptureClient
        {
            int GetBuffer(out IntPtr ppData, out uint pNumFramesToRead, out uint pdwFlags, out ulong pu64DevicePosition, out ulong pu64QPCPosition);
            int ReleaseBuffer(uint NumFramesRead);
            int GetNextPacketSize(out uint pNumFramesInNextPacket);
        }

        [StructLayout(LayoutKind.Sequential, Pack = 1)]
        struct WAVEFORMATEX
        {
            public ushort wFormatTag;
            public ushort nChannels;
            public uint nSamplesPerSec;
            public uint nAvgBytesPerSec;
            public ushort nBlockAlign;
            public ushort wBitsPerSample;
            public ushort cbSize;
        }

        // Lightweight 2nd-order biquad filter for real-time 3-band crossover (Bass / Mid / High)
        struct Biquad
        {
            double b0, b1, b2, a1, a2;
            double z1, z2;

            public void SetLowPass(double fc, double fs, double q)
            {
                double w0 = 2.0 * Math.PI * fc / fs;
                double c = Math.Cos(w0);
                double s = Math.Sin(w0);
                double alpha = s / (2.0 * q);
                double a0 = 1.0 + alpha;
                b0 = ((1.0 - c) * 0.5) / a0;
                b1 = (1.0 - c) / a0;
                b2 = ((1.0 - c) * 0.5) / a0;
                a1 = (-2.0 * c) / a0;
                a2 = (1.0 - alpha) / a0;
                z1 = 0.0; z2 = 0.0;
            }

            public void SetHighPass(double fc, double fs, double q)
            {
                double w0 = 2.0 * Math.PI * fc / fs;
                double c = Math.Cos(w0);
                double s = Math.Sin(w0);
                double alpha = s / (2.0 * q);
                double a0 = 1.0 + alpha;
                b0 = ((1.0 + c) * 0.5) / a0;
                b1 = -(1.0 + c) / a0;
                b2 = ((1.0 + c) * 0.5) / a0;
                a1 = (-2.0 * c) / a0;
                a2 = (1.0 - alpha) / a0;
                z1 = 0.0; z2 = 0.0;
            }

            public double Process(double x)
            {
                double y = b0 * x + z1;
                z1 = b1 * x - a1 * y + z2;
                z2 = b2 * x - a2 * y;
                return y;
            }
        }

        static bool IsParentAlive(int parentPid)
        {
            if (parentPid <= 0) return true;
            try
            {
                using (var p = Process.GetProcessById(parentPid))
                {
                    return !p.HasExited;
                }
            }
            catch
            {
                return false;
            }
        }

        [STAThread]
        static void Main(string[] args)
        {
            int port = 47821;
            int parentPid = -1;
            int maxSeconds = 0;

            for (int i = 0; i < args.Length; i++)
            {
                if (args[i] == "--port" && i + 1 < args.Length)
                    int.TryParse(args[++i], out port);
                else if (args[i] == "--parent-pid" && i + 1 < args.Length)
                    int.TryParse(args[++i], out parentPid);
                else if (args[i] == "--max-seconds" && i + 1 < args.Length)
                    int.TryParse(args[++i], out maxSeconds);
            }

            var udp = new UdpClient();
            var startWatch = Stopwatch.StartNew();
            var parentCheckWatch = Stopwatch.StartNew();

            while (true)
            {
                if (maxSeconds > 0 && startWatch.Elapsed.TotalSeconds >= maxSeconds)
                    break;
                if (parentPid > 0 && parentCheckWatch.ElapsedMilliseconds > 500)
                {
                    parentCheckWatch.Restart();
                    if (!IsParentAlive(parentPid))
                        break;
                }

                IMMDeviceEnumerator enumerator = null;
                IMMDevice device = null;
                IAudioClient audioClient = null;
                IAudioCaptureClient captureClient = null;
                IntPtr mixFmtPtr = IntPtr.Zero;

                try
                {
                    Type enumType = Type.GetTypeFromCLSID(CLSID_MMDeviceEnumerator);
                    enumerator = (IMMDeviceEnumerator)Activator.CreateInstance(enumType);
                    Marshal.ThrowExceptionForHR(enumerator.GetDefaultAudioEndpoint(eRender, eConsole, out device));

                    Guid iidClient = IID_IAudioClient;
                    object clientObj;
                    Marshal.ThrowExceptionForHR(device.Activate(ref iidClient, CLSCTX_ALL, IntPtr.Zero, out clientObj));
                    audioClient = (IAudioClient)clientObj;

                    Marshal.ThrowExceptionForHR(audioClient.GetMixFormat(out mixFmtPtr));
                    WAVEFORMATEX fmt = (WAVEFORMATEX)Marshal.PtrToStructure(mixFmtPtr, typeof(WAVEFORMATEX));

                    bool isFloat = (fmt.wFormatTag == WAVE_FORMAT_IEEE_FLOAT);
                    if (fmt.wFormatTag == WAVE_FORMAT_EXTENSIBLE && fmt.cbSize >= 22)
                    {
                        byte[] guidBytes = new byte[16];
                        Marshal.Copy(IntPtr.Add(mixFmtPtr, 18 + 6), guidBytes, 0, 16);
                        isFloat = new Guid(guidBytes) == KSDATAFORMAT_SUBTYPE_IEEE_FLOAT;
                    }

                    int channels = Math.Max(1, (int)fmt.nChannels);
                    int sampleRate = Math.Max(8000, (int)fmt.nSamplesPerSec);
                    int bitsPerSample = Math.Max(8, (int)fmt.wBitsPerSample);

                    // 100ms loopback buffer
                    Marshal.ThrowExceptionForHR(audioClient.Initialize(
                        AUDCLNT_SHAREMODE_SHARED,
                        AUDCLNT_STREAMFLAGS_LOOPBACK,
                        1000000,
                        0,
                        mixFmtPtr,
                        IntPtr.Zero));

                    Guid iidCap = IID_IAudioCaptureClient;
                    object capObj;
                    Marshal.ThrowExceptionForHR(audioClient.GetService(ref iidCap, out capObj));
                    captureClient = (IAudioCaptureClient)capObj;

                    Biquad lpBass = new Biquad();
                    lpBass.SetLowPass(155.0, sampleRate, 0.707);
                    Biquad lpMid = new Biquad();
                    lpMid.SetLowPass(1650.0, sampleRate, 0.707);
                    Biquad hpHigh = new Biquad();
                    hpHigh.SetHighPass(1650.0, sampleRate, 0.707);

                    Marshal.ThrowExceptionForHR(audioClient.Start());

                    double sumBassSq = 0.0, sumMidSq = 0.0, sumHighSq = 0.0;
                    int sampleCount = 0;
                    var sendWatch = Stopwatch.StartNew();

                    while (true)
                    {
                        if (maxSeconds > 0 && startWatch.Elapsed.TotalSeconds >= maxSeconds)
                            return;
                        if (parentPid > 0 && parentCheckWatch.ElapsedMilliseconds > 500)
                        {
                            parentCheckWatch.Restart();
                            if (!IsParentAlive(parentPid))
                                return;
                        }

                        uint packetLength;
                        int hr = captureClient.GetNextPacketSize(out packetLength);
                        if (hr == AUDCLNT_E_DEVICE_INVALIDATED)
                            break;

                        while (packetLength > 0)
                        {
                            IntPtr dataPtr;
                            uint numFrames;
                            uint flags;
                            ulong devPos, qpcPos;
                            hr = captureClient.GetBuffer(out dataPtr, out numFrames, out flags, out devPos, out qpcPos);
                            if (hr == AUDCLNT_E_DEVICE_INVALIDATED)
                                break;

                            if (hr >= 0 && numFrames > 0)
                            {
                                bool silent = (flags & AUDCLNT_BUFFERFLAGS_SILENT) != 0;
                                if (!silent && dataPtr != IntPtr.Zero)
                                {
                                    int bytesPerSample = bitsPerSample / 8;
                                    int frameStride = channels * bytesPerSample;
                                    byte[] buf = new byte[numFrames * frameStride];
                                    Marshal.Copy(dataPtr, buf, 0, buf.Length);

                                    for (int f = 0; f < numFrames; f++)
                                    {
                                        double mono = 0.0;
                                        int baseOff = f * frameStride;
                                        for (int ch = 0; ch < channels; ch++)
                                        {
                                            int off = baseOff + ch * bytesPerSample;
                                            if (isFloat && bytesPerSample == 4)
                                                mono += BitConverter.ToSingle(buf, off);
                                            else if (bytesPerSample == 2)
                                                mono += BitConverter.ToInt16(buf, off) / 32768.0;
                                            else if (bytesPerSample == 4)
                                                mono += BitConverter.ToInt32(buf, off) / 2147483648.0;
                                        }
                                        mono /= channels;

                                        double b = lpBass.Process(mono);
                                        double m = lpMid.Process(mono) - b;
                                        double h = hpHigh.Process(mono);

                                        sumBassSq += b * b;
                                        sumMidSq += m * m;
                                        sumHighSq += h * h;
                                        sampleCount++;
                                    }
                                }
                                else
                                {
                                    sampleCount += (int)numFrames;
                                }
                                captureClient.ReleaseBuffer(numFrames);
                            }

                            hr = captureClient.GetNextPacketSize(out packetLength);
                            if (hr == AUDCLNT_E_DEVICE_INVALIDATED)
                                break;
                        }

                        if (hr == AUDCLNT_E_DEVICE_INVALIDATED)
                            break;

                        if (sendWatch.ElapsedMilliseconds >= 16)
                        {
                            sendWatch.Restart();
                            float bassRms = 0f, midRms = 0f, highRms = 0f;
                            if (sampleCount > 0)
                            {
                                bassRms = (float)Math.Sqrt(sumBassSq / sampleCount);
                                midRms = (float)Math.Sqrt(sumMidSq / sampleCount);
                                highRms = (float)Math.Sqrt(sumHighSq / sampleCount);
                                sumBassSq = 0.0; sumMidSq = 0.0; sumHighSq = 0.0;
                                sampleCount = 0;
                            }
                            string payload = string.Format(CultureInfo.InvariantCulture, "{0:F4},{1:F4},{2:F4}", bassRms, midRms, highRms);
                            byte[] pkt = Encoding.ASCII.GetBytes(payload);
                            udp.Send(pkt, pkt.Length, "127.0.0.1", port);
                        }

                        Thread.Sleep(5);
                    }
                }
                catch
                {
                    Thread.Sleep(400);
                }
                finally
                {
                    if (mixFmtPtr != IntPtr.Zero) Marshal.FreeCoTaskMem(mixFmtPtr);
                    if (audioClient != null)
                    {
                        try { audioClient.Stop(); } catch { }
                        Marshal.ReleaseComObject(audioClient);
                    }
                    if (captureClient != null) Marshal.ReleaseComObject(captureClient);
                    if (device != null) Marshal.ReleaseComObject(device);
                    if (enumerator != null) Marshal.ReleaseComObject(enumerator);
                }
            }
        }
    }
}
