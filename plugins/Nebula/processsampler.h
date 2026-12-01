#pragma once

#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqml.h>

#include <sys/types.h>

class ProcessSampler : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(bool running READ running WRITE setRunning NOTIFY runningChanged)
    Q_PROPERTY(int interval READ interval WRITE setInterval NOTIFY intervalChanged)
    Q_PROPERTY(int maxItems READ maxItems WRITE setMaxItems NOTIFY maxItemsChanged)
    Q_PROPERTY(QVariantList processes READ processes NOTIFY processesChanged)

public:
    explicit ProcessSampler(QObject *parent = nullptr);

    bool running() const { return m_running; }
    void setRunning(bool running);
    int interval() const { return m_timer.interval(); }
    void setInterval(int ms);
    int maxItems() const { return m_maxItems; }
    void setMaxItems(int n);
    QVariantList processes() const { return m_processes; }

    Q_INVOKABLE void sampleNow();

signals:
    void runningChanged();
    void intervalChanged();
    void maxItemsChanged();
    void processesChanged();

private:
    struct ProcSample {
        quint64 ticks = 0;
        quint64 rssPages = 0;
        QString name;
    };

    void sample();

    bool m_running = false;
    int m_maxItems = 0;
    QTimer m_timer;

    bool m_havePrev = false;
    quint64 m_prevTotal = 0;
    QHash<qint64, quint64> m_prevProcTicks;

    QVariantList m_processes;
    quint64 m_memTotalKb = 0;
    long m_pageSize = 4096;
};
