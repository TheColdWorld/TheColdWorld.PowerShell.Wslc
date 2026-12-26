if ($null -eq ('WslContainer' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections;
using System.Globalization;
using System.Reflection;

public class WslContainer : IDisposable
{
    public string Name { get; set; }
    public string Id { get; set; }
    public string SessionName { get; set; }
    public object SdkContainer { get; set; }
    public string OwnerModuleInstanceId { get; set; }
    public bool IsDisposed { get; set; }
    public string State { get; set; }

    public static IDictionary LocalizedData { get; set; }

    public WslContainer(
        string name,
        string id,
        string sessionName,
        object sdkContainer,
        string ownerModuleInstanceId,
        string state)
    {
        Name = name;
        Id = id;
        SessionName = sessionName;
        SdkContainer = sdkContainer;
        OwnerModuleInstanceId = ownerModuleInstanceId;
        IsDisposed = false;
        State = state;
    }

    public override string ToString()
    {
        return Name;
    }

    private static string FormatMessage(string key, params object[] arguments)
    {
        string format = null;
        if (LocalizedData != null)
        {
            object value = LocalizedData[key];
            if (value != null)
            {
                format = value.ToString();
            }
        }
        if (string.IsNullOrEmpty(format))
        {
            format = key;
        }
        return string.Format(CultureInfo.InvariantCulture, format, arguments);
    }

    private static object GetUnderlyingObject(object target)
    {
        Type type = target.GetType();
        if (type.FullName == "System.Management.Automation.PSObject")
        {
            PropertyInfo baseProperty = type.GetProperty("BaseObject", BindingFlags.Public | BindingFlags.Instance);
            if (baseProperty != null)
            {
                object baseObject = baseProperty.GetValue(target, null);
                if (baseObject != null)
                {
                    return baseObject;
                }
            }
        }
        return target;
    }

    private object GetSdkState()
    {
        object underlying = GetUnderlyingObject(SdkContainer);
        PropertyInfo property = underlying.GetType().GetProperty("State", BindingFlags.Public | BindingFlags.Instance);
        if (property != null)
        {
            return property.GetValue(underlying, null);
        }
        dynamic sdkContainer = SdkContainer;
        return sdkContainer.State;
    }

    private static bool TryInvokeSdkMethod(object target, string methodName, object[] arguments, out object result)
    {
        object underlying = GetUnderlyingObject(target);
        foreach (MethodInfo method in underlying.GetType().GetMethods(BindingFlags.Public | BindingFlags.Instance))
        {
            if (method.Name != methodName)
            {
                continue;
            }
            ParameterInfo[] parameters = method.GetParameters();
            if (parameters.Length != arguments.Length)
            {
                continue;
            }

            object[] convertedArguments = new object[arguments.Length];
            bool compatible = true;
            for (int index = 0; index < arguments.Length; index++)
            {
                object argument = arguments[index];
                Type parameterType = parameters[index].ParameterType;
                if (argument == null)
                {
                    convertedArguments[index] = null;
                    continue;
                }
                if (parameterType.IsEnum && argument is string)
                {
                    try
                    {
                        convertedArguments[index] = Enum.Parse(parameterType, (string)argument, true);
                    }
                    catch
                    {
                        compatible = false;
                        break;
                    }
                }
                else if (parameterType.IsAssignableFrom(argument.GetType()))
                {
                    convertedArguments[index] = argument;
                }
                else
                {
                    compatible = false;
                    break;
                }
            }
            if (!compatible)
            {
                continue;
            }

            result = method.Invoke(underlying, convertedArguments);
            return true;
        }

        result = null;
        return false;
    }

    private void InvokeSdkStart()
    {
        object result;
        if (TryInvokeSdkMethod(SdkContainer, "Start", new object[0], out result))
        {
            return;
        }
        dynamic sdkContainer = SdkContainer;
        sdkContainer.Start();
    }

    private void InvokeSdkStop(object signal, TimeSpan timeout)
    {
        object result;
        if (TryInvokeSdkMethod(SdkContainer, "Stop", new object[] { signal, timeout }, out result))
        {
            return;
        }
        dynamic sdkContainer = SdkContainer;
        sdkContainer.Stop(signal, timeout);
    }

    private void InvokeSdkDelete(object option)
    {
        object result;
        if (TryInvokeSdkMethod(SdkContainer, "Delete", new object[] { option }, out result))
        {
            return;
        }
        dynamic sdkContainer = SdkContainer;
        sdkContainer.Delete(option);
    }

    private static void InvokeSdkDispose(object target)
    {
        object result;
        if (TryInvokeSdkMethod(target, "Dispose", new object[0], out result))
        {
            return;
        }
        dynamic sdkContainer = target;
        sdkContainer.Dispose();
    }

    public void RefreshState()
    {
        if (IsDisposed)
        {
            return;
        }
        if (SdkContainer == null)
        {
            State = "Deleted";
            return;
        }
        try
        {
            object state = GetSdkState();
            State = state == null ? null : state.ToString();
        }
        catch
        {
            State = "Invalid";
        }
    }

    public void Start()
    {
        if (IsDisposed)
        {
            throw new ObjectDisposedException(Name, FormatMessage("ContainerDisposed", Name));
        }
        if (SdkContainer == null)
        {
            throw new InvalidOperationException(FormatMessage("ContainerDeleted", Name));
        }

        RefreshState();
        if (State == "Running")
        {
            return;
        }
        if (State == "Deleted")
        {
            throw new InvalidOperationException(FormatMessage("ContainerDeleted", Name));
        }

        try
        {
            InvokeSdkStart();
            RefreshState();
        }
        catch (Exception exception)
        {
            throw new InvalidOperationException(
                FormatMessage("ContainerStartFailed", Name, exception.Message),
                exception);
        }
    }

    public void Stop()
    {
        Stop("SIGTERM", TimeSpan.FromSeconds(10));
    }

    public void Stop(string signal, TimeSpan timeout)
    {
        if (IsDisposed)
        {
            throw new ObjectDisposedException(Name, FormatMessage("ContainerDisposed", Name));
        }
        if (timeout < TimeSpan.Zero)
        {
            throw new ArgumentOutOfRangeException("Timeout", FormatMessage("ContainerStopTimeoutInvalid"));
        }
        if (SdkContainer == null)
        {
            State = "Deleted";
            return;
        }

        RefreshState();
        if (State != "Running")
        {
            return;
        }

        try
        {
            InvokeSdkStop(signal, timeout);
            RefreshState();
        }
        catch (Exception exception)
        {
            throw new InvalidOperationException(
                FormatMessage("ContainerStopFailed", Name, exception.Message),
                exception);
        }
    }

    public void Delete()
    {
        Delete(false);
    }

    public void Delete(bool force)
    {
        if (IsDisposed)
        {
            throw new ObjectDisposedException(Name, FormatMessage("ContainerDisposed", Name));
        }
        if (SdkContainer == null)
        {
            State = "Deleted";
            return;
        }

        RefreshState();
        if (State == "Deleted")
        {
            return;
        }
        if (State == "Running" && !force)
        {
            throw new InvalidOperationException(FormatMessage("ContainerDeleteRunning", Name));
        }

        string optionName = force ? "Force" : "None";
        try
        {
            InvokeSdkDelete(optionName);
            State = "Deleted";
        }
        catch (Exception exception)
        {
            throw new InvalidOperationException(
                FormatMessage("ContainerDeleteFailed", Name, exception.Message),
                exception);
        }
    }

    public void Dispose()
    {
        if (IsDisposed)
        {
            return;
        }
        IsDisposed = true;

        object sdkContainer = SdkContainer;
        if (sdkContainer == null)
        {
            return;
        }

        try
        {
            InvokeSdkDispose(sdkContainer);
        }
        catch
        {
        }
        finally
        {
            SdkContainer = null;
        }
    }
}
'@
}
