#include "processsampler.h"

#include <QDir>
#include <QFile>

#include <algorithm>
#include <unistd.h>
#include <utility>

namespace {

QByteArray readFile(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly))
        return {};
    return f.readAll();
}

quint64 readTotalCpu()
{
    const QByteArray data = readFile(QStringLiteral("/proc/stat"));
    const int nl = data.indexOf('\n');
    const QByteArray line = nl >= 0 ? data.left(nl) : data;
    if (!line.startsWith("cpu "))
        return 0;
    const QList<QByteArray> parts = line.simplified().split(' ');
    quint64 total = 0;
    for (int i = 1; i < parts.size(); ++i)
        total += parts.at(i).toULongLong();
    return total;
}

quint64 readMemTotalKb()
{
    const QByteArray data = readFile(QStringLiteral("/proc/meminfo"));
    for (const QByteArray &line : data.split('\n')) {
        if (line.startsWith("MemTotal:")) {
            const QList<QByteArray> parts = line.simplified().split(' ');
            if (parts.size() >= 2)
                return parts.at(1).toULongLong();
            break;
        }
    }
    return 0;
}

struct ProcRow {
    QString name;
    quint64 ticks = 0;
    quint64 rssPages = 0;
};

bool readProc(const QString &statPath, ProcRow &out)
{
    const QByteArray data = readFile(statPath);
    if (data.isEmpty())
        return false;

    const int lpar = data.indexOf('(');
    const int rpar = data.lastIndexOf(')');
    if (lpar < 0 || rpar <= lpar)
        return false;

    out.name = QString::fromUtf8(data.mid(lpar + 1, rpar - lpar - 1));
    const QByteArray rest = data.mid(rpar + 2); // skip ") "
    const QList<QByteArray> parts = rest.simplified().split(' ');
    // parts[0]=state(3) ... [11]=utime(14), [12]=stime(15), [21]=rss(24)
    if (parts.size() < 22)
        return false;

    const quint64 utime = parts.at(11).toULongLong();
    const quint64 stime = parts.at(12).toULongLong();
    out.ticks = utime + stime;
    out.rssPages = parts.at(21).toULongLong();
    return true;
}

}

ProcessSampler::ProcessSampler(QObject *parent)
    : QObject(parent)
{
    m_pageSize = sysconf(_SC_PAGESIZE);
    if (m_pageSize <= 0)
        m_pageSize = 4096;
    m_memTotalKb = readMemTotalKb();
    m_timer.setInterval(3000);
    connect(&m_timer, &QTimer::timeout, this, &ProcessSampler::sample);
}

void ProcessSampler::setRunning(bool running)
{
    if (m_running == running)
        return;
    m_running = running;
    if (running) {
        m_timer.start();
        sampleNow();
    } else {
        m_timer.stop();
        m_havePrev = false;
        m_prevTotal = 0;
        m_prevProcTicks.clear();
        if (!m_processes.isEmpty()) {
            m_processes.clear();
            emit processesChanged();
        }
    }
    emit runningChanged();
}

void ProcessSampler::setInterval(int ms)
{
    ms = qMax(250, ms);
    if (m_timer.interval() == ms)
        return;
    m_timer.setInterval(ms);
    emit intervalChanged();
}

void ProcessSampler::setMaxItems(int n)
{
    n = qBound(1, n, 200);
    if (m_maxItems == n)
        return;
    m_maxItems = n;
    emit maxItemsChanged();
    if (m_running)
        sample();
}

void ProcessSampler::sampleNow()
{
    if (!m_running)
        return;
    sample();
}

void ProcessSampler::sample()
{
    if (m_memTotalKb == 0)
        m_memTotalKb = readMemTotalKb();

    const quint64 total = readTotalCpu();
    const quint64 totalDelta = (m_havePrev && total > m_prevTotal) ? (total - m_prevTotal) : 0;
    const qreal memTotalBytes = m_memTotalKb > 0 ? qreal(m_memTotalKb) * 1024.0 : 1.0;

    QHash<QString, qreal> cpuByName;
    QHash<QString, qreal> memByName;
    QHash<qint64, quint64> nextTicks;

    const QDir procDir(QStringLiteral("/proc"));
    const QStringList entries = procDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QString &entry : entries) {
        bool ok = false;
        const qint64 pid = entry.toLongLong(&ok);
        if (!ok)
            continue;

        ProcRow row;
        if (!readProc(procDir.filePath(entry) + QStringLiteral("/stat"), row))
            continue;

        nextTicks.insert(pid, row.ticks);

        const qreal memPct = (qreal(row.rssPages) * qreal(m_pageSize) / memTotalBytes) * 100.0;
        memByName[row.name] += memPct;

        if (totalDelta > 0) {
            const auto it = m_prevProcTicks.constFind(pid);
            if (it != m_prevProcTicks.constEnd() && row.ticks >= it.value()) {
                const quint64 dt = row.ticks - it.value();
                cpuByName[row.name] += (qreal(dt) / qreal(totalDelta)) * 100.0;
            }
        }
    }

    m_prevTotal = total;
    m_prevProcTicks = std::move(nextTicks);
    const bool hadPrev = m_havePrev;
    m_havePrev = true;

    QVariantList list;
    if (hadPrev && totalDelta > 0) {
        list.reserve(memByName.size());
        for (auto it = memByName.constBegin(); it != memByName.constEnd(); ++it) {
            const QString &name = it.key();
            QVariantMap obj;
            obj.insert(QStringLiteral("name"), name);
            obj.insert(QStringLiteral("cpu"), cpuByName.value(name, 0.0));
            obj.insert(QStringLiteral("mem"), it.value());
            list.append(obj);
        }
        std::sort(list.begin(), list.end(), [](const QVariant &a, const QVariant &b) {
            const QVariantMap am = a.toMap();
            const QVariantMap bm = b.toMap();
            const qreal ac = am.value(QStringLiteral("cpu")).toReal();
            const qreal bc = bm.value(QStringLiteral("cpu")).toReal();
            if (ac != bc)
                return ac > bc;
            return am.value(QStringLiteral("mem")).toReal() > bm.value(QStringLiteral("mem")).toReal();
        });
        if (m_maxItems > 0 && list.size() > m_maxItems)
            list = list.mid(0, m_maxItems);
    }

    m_processes = list;
    emit processesChanged();
}
